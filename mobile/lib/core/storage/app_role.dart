import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Ce que l'utilisateur vient faire : manger, ou tenir sa gargote.
enum AppRole { customer, owner }

/// Profil choisi à l'écran d'accueil, gardé d'un lancement à l'autre.
/// Null tant que rien n'est choisi : l'appli affiche alors l'accueil.
class AppRoleController extends ChangeNotifier {
  AppRoleController._();

  static final AppRoleController instance = AppRoleController._();

  static const _key = 'sg_app_role';
  final _storage = const FlutterSecureStorage(aOptions: AndroidOptions());

  AppRole? role;
  bool loaded = false;

  Future<void> load() async {
    try {
      final value = await _storage.read(key: _key);
      role = AppRole.values.where((r) => r.name == value).firstOrNull;
    } catch (_) {
      // Stockage illisible : on repasse simplement par l'accueil
      role = null;
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> choose(AppRole? value) async {
    role = value;
    notifyListeners();
    if (value == null) {
      await _storage.delete(key: _key);
    } else {
      await _storage.write(key: _key, value: value.name);
    }
  }
}
