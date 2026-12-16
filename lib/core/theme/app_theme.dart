import 'package:flutter/material.dart';

class AppColors {
  static bool isDark = false;

  // Aydınlık Palet
  static const Color _lightPrimary = Color(0xFF145E38);
  static const Color _lightPrimaryDark = Color(0xFF0E4529);
  static const Color _lightPrimarySoft = Color(0xFFE9F4EE);
  static const Color _lightBackground = Color(0xFFF6F7F5);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightInputFill = Color(0xFFEFF2EF);
  static const Color _lightBorder = Color(0xFFE2E7E3);
  static const Color _lightTextPrimary = Color(0xFF1A241E);
  static const Color _lightTextSecondary = Color(0xFF637068);
  static const Color _lightWarning = Color(0xFFD97706);
  static const Color _lightDanger = Color(0xFFDC2626);

  // Şık Orman-Obsidyen Karanlık Palet
  static const Color _darkPrimary = Color(0xFF22A861);
  static const Color _darkPrimaryDark = Color(0xFF4ADE80);
  static const Color _darkPrimarySoft = Color(0xFF153123);
  static const Color _darkBackground = Color(0xFF0C120E);
  static const Color _darkSurface = Color(0xFF141E18);
  static const Color _darkInputFill = Color(0xFF1C2A22);
  static const Color _darkBorder = Color(0xFF25372C);
  static const Color _darkTextPrimary = Color(0xFFEEF4F0);
  static const Color _darkTextSecondary = Color(0xFF93A69A);
  static const Color _darkWarning = Color(0xFFF59E0B);
  static const Color _darkDanger = Color(0xFFF87171);

  static Color get primary => isDark ? _darkPrimary : _lightPrimary;
  static Color get primaryDark => isDark ? _darkPrimaryDark : _lightPrimaryDark;
  static Color get primarySoft => isDark ? _darkPrimarySoft : _lightPrimarySoft;
  static Color get background => isDark ? _darkBackground : _lightBackground;
  static Color get surface => isDark ? _darkSurface : _lightSurface;
  static Color get inputFill => isDark ? _darkInputFill : _lightInputFill;
  static Color get border => isDark ? _darkBorder : _lightBorder;
  static Color get textPrimary => isDark ? _darkTextPrimary : _lightTextPrimary;
  static Color get textSecondary =>
      isDark ? _darkTextSecondary : _lightTextSecondary;
  static Color get warning => isDark ? _darkWarning : _lightWarning;
  static Color get danger => isDark ? _darkDanger : _lightDanger;
}

class AppTheme {
  static ThemeData get light {
    final baseText = ThemeData.light().textTheme;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF6F7F5),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF145E38),
        brightness: Brightness.light,
        primary: const Color(0xFF145E38),
        surface: const Color(0xFFFFFFFF),
      ),
      textTheme: baseText.apply(
        bodyColor: const Color(0xFF1A241E),
        displayColor: const Color(0xFF1A241E),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFFFFFFF),
        foregroundColor: Color(0xFF1A241E),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE2E7E3),
        thickness: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFFFFFFFF),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFE2E7E3), width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF145E38),
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 50),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  static ThemeData get dark {
    final baseText = ThemeData.dark().textTheme;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF0C120E),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF22A861),
        brightness: Brightness.dark,
        primary: const Color(0xFF22A861),
        surface: const Color(0xFF141E18),
      ),
      textTheme: baseText.apply(
        bodyColor: const Color(0xFFEEF4F0),
        displayColor: const Color(0xFFEEF4F0),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF141E18),
        foregroundColor: Color(0xFFEEF4F0),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF25372C),
        thickness: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF141E18),
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xFF141E18),
        surfaceTintColor: Colors.transparent,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF1C2A22),
        selectedColor: const Color(0xFF153123),
        side: const BorderSide(color: Color(0xFF25372C)),
        labelStyle: const TextStyle(color: Color(0xFFEEF4F0)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF141E18),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF25372C), width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF22A861),
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 50),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}