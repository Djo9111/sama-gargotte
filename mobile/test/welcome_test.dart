import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sama_gargotte/core/theme/app_theme.dart';
import 'package:sama_gargotte/features/welcome/welcome_screen.dart';

void main() {
  testWidgets('l\'accueil propose de manger ou de tenir une gargote', (
    tester,
  ) async {
    // Petit écran Android : rien ne doit déborder
    tester.view.physicalSize = const Size(720, 1440);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const WelcomeScreen()),
    );
    // Les plats flottent en boucle : on attend la fin de l'entrée en scène
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Sama Gargotte'), findsOneWidget);
    expect(find.text('Manger'), findsOneWidget);
    expect(find.text('J\'ai une gargote'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
