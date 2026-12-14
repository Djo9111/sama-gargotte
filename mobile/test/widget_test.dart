import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sama_gargotte/core/theme/app_theme.dart';

void main() {
  test('le thème utilise la couleur principale de Sama Gargotte', () {
    final theme = AppTheme.light;

    expect(theme.colorScheme.primary, AppTheme.primary);
    expect(theme.scaffoldBackgroundColor, isA<Color>());
  });
}
