import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';

import '../../core/network/api_client.dart';
import 'data/auth_repository.dart';
import 'models/auth_user.dart';

enum AuthStatus { checking, authenticated, unauthenticated }

/// État d'authentification partagé par toute l'application.
class AuthController extends ChangeNotifier {
  AuthController._() {
    _expirySubscription = ApiClient.instance.onSessionExpired.listen(
      (_) => _handleSessionExpired(),
    );
  }

  static final AuthController instance = AuthController._();

  final AuthRepository _repository = AuthRepository();
  late final StreamSubscription<void> _expirySubscription;

  AuthStatus status = AuthStatus.checking;
  AuthUser? user;

  /// Au démarrage : on vérifie la session auprès du serveur, et pas
  /// seulement la présence d'un token local. Un compte supprimé ou
  /// déconnecté ailleurs doit être détecté tout de suite.
  Future<void> bootstrap() async {
    if (!await _repository.hasStoredSession()) {
      _setUnauthenticated();
      return;
    }

    try {
      user = await _repository.currentUser();
      status = AuthStatus.authenticated;
      notifyListeners();
    } catch (_) {
      await _repository.logout();
      _setUnauthenticated();
    }
  }

  Future<void> login({
    required String phoneNumber,
    required String password,
  }) async {
    await _repository.login(phoneNumber: phoneNumber, password: password);
    await _loadCurrentUser();
  }

  /// « Continuer avec Google ». Retourne faux si l'utilisateur a fermé la
  /// fenêtre de Google sans choisir de compte : ce n'est pas une erreur.
  Future<bool> loginWithGoogle() async {
    final google = GoogleSignIn.instance;
    _googleReady ??= google.initialize(
      serverClientId: AppConfig.googleServerClientId,
    );

    final String? idToken;
    try {
      await _googleReady;
      final account = await google.authenticate();
      idToken = account.authentication.idToken;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      debugPrint('Connexion Google : ${error.code} ${error.description}');
      throw ApiException(message: 'Connexion avec Google impossible');
    }
    if (idToken == null) {
      throw ApiException(message: 'Connexion avec Google impossible');
    }

    await _repository.loginWithGoogle(idToken);
    await _loadCurrentUser();
    return true;
  }

  Future<void>? _googleReady;

  /// Demande d'inscription.
  ///
  /// Retourne vrai si un code doit être saisi. Si le serveur n'exige pas
  /// de vérification, la session est déjà ouverte au retour.
  Future<bool> startRegistration({
    required String phoneNumber,
    required String fullName,
    required String password,
  }) async {
    final verificationRequired = await _repository.startRegistration(
      phoneNumber: phoneNumber,
      fullName: fullName,
      password: password,
    );

    if (!verificationRequired) {
      await _loadCurrentUser();
    }

    return verificationRequired;
  }

  Future<void> resendCode(String phoneNumber) =>
      _repository.resendCode(phoneNumber);

  /// Vérification du code : le compte est créé côté serveur et
  /// l'utilisateur se retrouve connecté.
  Future<void> verifyPhone({
    required String phoneNumber,
    required String code,
  }) async {
    await _repository.verifyPhone(phoneNumber: phoneNumber, code: code);
    await _loadCurrentUser();
  }

  Future<void> logout() async {
    await _repository.logout();
    if (_googleReady != null) {
      // Pour pouvoir choisir un autre compte Google à la prochaine connexion
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    _setUnauthenticated();
  }

  Future<void> _loadCurrentUser() async {
    user = await _repository.currentUser();
    status = AuthStatus.authenticated;
    notifyListeners();
  }

  void _handleSessionExpired() {
    if (status == AuthStatus.unauthenticated) return;
    _setUnauthenticated();
  }

  void _setUnauthenticated() {
    user = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  @override
  void dispose() {
    _expirySubscription.cancel();
    super.dispose();
  }
}
