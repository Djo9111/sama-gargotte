import 'package:flutter/material.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_controller.dart';
import 'features/home/screens/home_screen.dart';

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
  @override
  void initState() {
    super.initState();
    // Le client consulte les gargotes sans compte : la session est
    // restaurée en arrière-plan, sans bloquer l'accueil.
    AuthController.instance.bootstrap();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sama Gargotte',
      debugShowCheckedModeBanner: false,
      navigatorKey: SamaGargotteApp.navigatorKey,
      theme: AppTheme.light,
      home: const HomeScreen(),
    );
  }
}
