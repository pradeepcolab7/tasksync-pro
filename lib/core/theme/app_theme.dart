import 'package:flutter/material.dart';

enum AppThemeChoice { light, dark, amoled, system }

class AppTheme {
  AppTheme._();

  static const Color navyPrimary = Color(0xFF0F172A);
  static const Color navySurface = Color(0xFF1E293B);
  static const Color tealAccent = Color(0xFF0D9488);
  static const Color tealLight = Color(0xFF14B8A6);
  static const Color neutralGrey = Color(0xFF64748B);
  static const Color lightBackground = Color(0xFFF8FAFC);

  static ThemeData buildLightTheme({Color accentColor = tealAccent}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accentColor,
      primary: navyPrimary,
      secondary: accentColor,
      surface: Colors.white,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: lightBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: navyPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accentColor,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    );
  }

  static ThemeData buildDarkTheme({
    Color accentColor = tealLight,
    bool amoled = false,
  }) {
    final bg = amoled ? Colors.black : const Color(0xFF0B1120);
    final surface = amoled ? const Color(0xFF0A0A0A) : navySurface;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accentColor,
      primary: accentColor,
      secondary: tealLight,
      surface: surface,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: amoled ? Colors.grey.shade900 : Colors.blueGrey.shade800,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accentColor,
        foregroundColor: Colors.black,
      ),
    );
  }
}
