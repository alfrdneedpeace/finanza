import 'package:flutter/material.dart';

class AppTheme {
  static const emerald = Color(0xFF10B981);
  static const income = Color(0xFF10B981);
  static const expense = Color(0xFFEF4444);

  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final bg = isDark ? const Color(0xFF0B1220) : Colors.white;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: emerald, brightness: b)
          .copyWith(primary: emerald, surface: bg),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bg,
        indicatorColor: emerald.withAlpha(51),
      ),
    );
  }
}
