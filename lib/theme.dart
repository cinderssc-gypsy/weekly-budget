import 'package:flutter/material.dart';

/// The bright "sunny pop" palette from the mockups.
class AppColors {
  static const ink = Color(0xFF22184A);
  static const quiet = Color(0xFF5B4F7A);
  static const cream = Color(0xFFFFF6DC);
  static const purple = Color(0xFF6A45F5);
  static const yellow = Color(0xFFFFD23F);
  static const mint = Color(0xFF6EE7B7);
  static const pink = Color(0xFFFF7AB6);
  static const pinkSoft = Color(0xFFFFB3D9);
  static const sky = Color(0xFF8FD3FF);
  static const peach = Color(0xFFFFB38A);
  static const lilac = Color(0xFFE6DEFF);
  static const white = Color(0xFFFFFFFF);
  static const coinGold = Color(0xFFE0A800);

  /// Example text in empty boxes: clearly paler than anything typed.
  static const hint = Color(0xFFA9A0C4);

  /// Colours used for bills and spending categories.
  static const swatches = [pink, sky, yellow, mint, peach, lilac];
}

const categoryColours = <String, Color>{
  'Food': AppColors.mint,
  'Transport': AppColors.sky,
  'Takeaway': AppColors.peach,
  'Shopping': AppColors.pink,
  'Fun': AppColors.yellow,
  'Other': AppColors.lilac,
};

Color categoryColour(String c) => categoryColours[c] ?? AppColors.lilac;

const double borderWidth = 2.5;

TextStyle display(double size, {Color color = AppColors.ink, FontWeight weight = FontWeight.w700}) =>
    TextStyle(fontFamily: 'Fredoka', fontSize: size, fontWeight: weight, color: color, height: 1.1);

TextStyle body(double size,
        {Color color = AppColors.ink, FontWeight weight = FontWeight.w700, double? height}) =>
    TextStyle(fontFamily: 'Nunito', fontSize: size, fontWeight: weight, color: color, height: height);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.purple,
    primary: AppColors.purple,
    surface: AppColors.cream,
    onSurface: AppColors.ink,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.cream,
    fontFamily: 'Nunito',
    textTheme: ThemeData.light().textTheme.apply(
          fontFamily: 'Nunito',
          bodyColor: AppColors.ink,
          displayColor: AppColors.ink,
        ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: body(15, color: AppColors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.cream,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.ink, width: borderWidth),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: const TextStyle(color: AppColors.hint, fontWeight: FontWeight.w600),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.ink, width: borderWidth),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.ink, width: borderWidth),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.purple, width: 3),
      ),
    ),
  );
}
