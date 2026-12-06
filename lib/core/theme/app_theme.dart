import 'package:flutter/material.dart';

/// Palet warna aplikasi (satu aksen teal).
class AppColors {
  const AppColors._();

  // Terang
  static const lightAccent = Color(0xFF0F766E);
  static const lightBackground = Color(0xFFF7F7F5);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE3E3DE);

  // Gelap
  static const darkAccent = Color(0xFF2DD4BF);
  static const darkBackground = Color(0xFF0E0F11);
  static const darkCard = Color(0xFF16181B);
  static const darkBorder = Color(0xFF2A2D32);
}

class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(
        brightness: Brightness.light,
        accent: AppColors.lightAccent,
        onAccent: Colors.white,
        background: AppColors.lightBackground,
        card: AppColors.lightCard,
        border: AppColors.lightBorder,
        text: const Color(0xFF16181B),
      );

  static ThemeData get dark => _build(
        brightness: Brightness.dark,
        accent: AppColors.darkAccent,
        onAccent: const Color(0xFF04201C),
        background: AppColors.darkBackground,
        card: AppColors.darkCard,
        border: AppColors.darkBorder,
        text: const Color(0xFFEDEDEA),
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color accent,
    required Color onAccent,
    required Color background,
    required Color card,
    required Color border,
    required Color text,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(
      primary: accent,
      onPrimary: onAccent,
      surface: card,
      onSurface: text,
      outline: border,
      outlineVariant: border,
    );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      dividerColor: border,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      // Kartu datar: garis tipis, tanpa bayangan.
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
      ),
      // Tombol besar dan jelas.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          shape: shape,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          shape: shape,
          side: BorderSide(color: border),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        elevation: 0,
        indicatorColor: accent.withValues(alpha: 0.16),
      ),
    );
  }
}
