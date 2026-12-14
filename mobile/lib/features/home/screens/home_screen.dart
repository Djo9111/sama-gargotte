import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/auth_controller.dart';
import '../../auth/screens/login_screen.dart';

/// Accueil provisoire : sera remplacé par la liste des gargotes proches
/// et les plats du jour. Sert pour l'instant à vérifier la connexion.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthController.instance,
      builder: (context, _) {
        final auth = AuthController.instance;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Sama Gargotte'),
            actions: [
              if (auth.status == AuthStatus.authenticated)
                IconButton(
                  tooltip: 'Se déconnecter',
                  icon: const Icon(Icons.logout),
                  onPressed: auth.logout,
                )
              else if (auth.status == AuthStatus.unauthenticated)
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const LoginScreen(returnToCaller: true),
                    ),
                  ),
                  child: const Text('Se connecter'),
                ),
            ],
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.restaurant_menu, size: 64, color: AppTheme.primary),
                  const SizedBox(height: 16),
                  const Text(
                    'On mange quoi aujourd\'hui ?',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    auth.user == null
                        ? 'Les gargotes autour de toi arrivent bientôt.'
                        : 'Bienvenue ${auth.user!.fullName}.',
                    style: const TextStyle(color: AppTheme.inkSoft),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
