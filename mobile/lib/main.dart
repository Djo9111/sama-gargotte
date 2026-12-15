import 'package:flutter/material.dart';

import 'core/config/app_config.dart';
import 'core/storage/app_role.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/home/screens/home_screen.dart';
import 'features/owner/screens/owner_screen.dart';
import 'features/welcome/welcome_screen.dart';

void main() {
  debugPrint('API utilisée : ${AppConfig.apiBaseUrl}');
  runApp(const SamaGargotteApp());
}

class SamaGargotteApp extends StatefulWidget {
  const SamaGargotteApp({super.key});

  static final navigatorKey = GlobalKey<NavigatorState>();

  @override
  State<SamaGargotteApp> createState() => _SamaGargotteAppState();
}

class _SamaGargotteAppState extends State<SamaGargotteApp> {
  final _role = AppRoleController.instance;

  @override
  void initState() {
    super.initState();
    // Le client consulte les gargotes sans compte : la session est
    // restaurée en arrière-plan, sans bloquer l'accueil.
    AuthController.instance.bootstrap();
    _role.load();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sama Gargotte',
      debugShowCheckedModeBanner: false,
      navigatorKey: SamaGargotteApp.navigatorKey,
      theme: AppTheme.light,
      home: ListenableBuilder(
        listenable: _role,
        builder: (context, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween(begin: 0.96, end: 1.0).animate(animation),
              child: child,
            ),
          ),
          child: _screenFor(_role),
        ),
      ),
    );
  }

  Widget _screenFor(AppRoleController role) {
    if (!role.loaded) {
      // Lecture du stockage : quelques millisecondes, aux couleurs de l'accueil
      return const ColoredBox(
        key: ValueKey('loading'),
        color: AppTheme.primary,
      );
    }
    return switch (role.role) {
      null => const WelcomeScreen(key: ValueKey('welcome')),
      AppRole.customer => const HomeScreen(key: ValueKey('customer')),
      AppRole.owner => const OwnerScreen(key: ValueKey('owner')),
    };
  }
}
