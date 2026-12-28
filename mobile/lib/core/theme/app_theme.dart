import 'package:flutter/material.dart';

/// Système de design de Sama Gargotte :
/// Terre cuite chaleureuse, safran lumineux, sable apaisant et encre profonde.
/// Conçu pour allier modernité, sobriété et lisibilité immédiate.
class AppTheme {
  const AppTheme._();

  // Polices : Bricolage pour les titres et les prix, Figtree pour le reste
  static const String fontDisplay = 'Bricolage';
  static const String fontBody = 'Figtree';

  // Couleurs de marque
  static const Color primary = Color(0xFFB4462A);
  static const Color primaryDark = Color(0xFF7E2D19);
  static const Color primarySoft = Color(0xFFFBECE7);
  static const Color accent = Color(0xFFD9922E);
  static const Color accentSoft = Color(0xFFF8ECDA);

  // Statuts sémantiques du plat du jour
  static const Color available = Color(0xFF247A4D);
  static const Color availableSoft = Color(0xFFE7F3EC);
  static const Color almostGone = Color(0xFF9C5410);
  static const Color almostGoneSoft = Color(0xFFFCF1E3);
  static const Color soldOut = Color(0xFFB3261E);
  static const Color soldOutSoft = Color(0xFFFCEAE8);

  // Surfaces, bordures et typographie
  static const Color sand = Color(0xFFFAF7F2);
  static const Color surface = Colors.white;
  static const Color surfaceMuted = Color(0xFFF2ECE3);
  static const Color border = Color(0xFFE7E0D5);
  static const Color borderStrong = Color(0xFFD4CABE);
  static const Color ink = Color(0xFF18222D);
  static const Color inkSoft = Color(0xFF5A6978);
  static const Color inkMuted = Color(0xFF66727F);

  /// L'ardoise : fond sombre réservé au plat du jour
  static const Color board = Color(0xFF2B1A14);
  static const Color boardSoft = Color(0xFFD8C6BC);
  static const Color boardPrice = Color(0xFFF5BD5C);

  // Visuels intégrés
  static const String heroAsset = 'assets/images/welcome_hero.jpg';

  // Ombres douces et sobres
  static const List<BoxShadow> softShadow = [
    BoxShadow(color: Color(0x0B18222D), blurRadius: 18, offset: Offset(0, 6)),
  ];

  // Échelle typographique des titres
  static const TextStyle display = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 32,
    height: 1.08,
    fontWeight: FontWeight.w800,
    color: ink,
    letterSpacing: -0.8,
  );
  static const TextStyle title = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 24,
    height: 1.12,
    fontWeight: FontWeight.w800,
    color: ink,
    letterSpacing: -0.5,
  );
  static const TextStyle heading = TextStyle(
    fontFamily: fontDisplay,
    fontSize: 20,
    height: 1.2,
    fontWeight: FontWeight.w700,
    color: ink,
    letterSpacing: -0.3,
  );

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      onPrimary: Colors.white,
      secondary: accent,
      onSecondary: Colors.white,
      surface: surface,
      onSurface: ink,
      error: soldOut,
      errorContainer: soldOutSoft,
      onErrorContainer: soldOut,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontBody,
      colorScheme: scheme,
      scaffoldBackgroundColor: sand,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: sand,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: heading,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: ink,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        titleLarge: TextStyle(
          color: ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: ink,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        bodyLarge: TextStyle(color: ink, height: 1.45),
        bodyMedium: TextStyle(color: ink, height: 1.4),
        bodySmall: TextStyle(color: inkSoft, height: 1.35),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: const TextStyle(
          color: inkMuted,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: const TextStyle(color: inkSoft),
        helperStyle: const TextStyle(color: inkSoft, fontSize: 12),
        prefixIconColor: inkSoft,
        suffixIconColor: inkSoft,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: soldOut, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: soldOut, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: border,
          disabledForegroundColor: inkMuted,
          elevation: 0,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontBody,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: surface,
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: borderStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontBody,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: fontBody,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primary,
        disabledColor: surfaceMuted,
        side: const BorderSide(color: border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: const TextStyle(
          color: ink,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: borderStrong,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: const Color(0x1F18222D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return inkSoft;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return available;
          return surfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return borderStrong;
        }),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: surface,
        indicatorColor: primarySoft,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected) ? primary : inkSoft,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: fontBody,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected) ? primary : inkSoft,
          ),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: inkSoft,
        indicatorColor: accent,
        dividerColor: Colors.transparent,
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: const TextStyle(
          fontFamily: fontBody,
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
