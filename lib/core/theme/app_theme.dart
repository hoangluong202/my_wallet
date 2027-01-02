import 'package:flutter/material.dart';

class AppTheme {
  static const income = Color(0xFF087F5B);
  static const expense = Color(0xFFB42318);
  static const gap = 8.0, inset = 16.0, radius = 12.0;
  static const digits = [FontFeature.tabularFigures()];
  static const amount = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    fontFeatures: digits,
  );

  static ThemeData get lightTheme {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2159B5))
          .copyWith(
            primary: const Color(0xFF2159B5),
            surface: Colors.white,
            surfaceContainerLow: const Color(0xFFF6F7F9),
            onSurface: const Color(0xFF18212F),
            onSurfaceVariant: const Color(0xFF526174),
            outlineVariant: const Color(0xFFE3E7ED),
            error: expense,
          ),
      textTheme: const TextTheme(
        headlineMedium: amount,
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        bodyMedium: TextStyle(fontSize: 15),
        bodySmall: TextStyle(fontSize: 13, color: Color(0xFF526174)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        space: 1,
        thickness: 1,
        color: Color(0xFFE3E7ED),
      ),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      ),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
    );
  }
}
