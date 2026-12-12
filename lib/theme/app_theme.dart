import 'package:flutter/material.dart';

/// Colours taken from the login and signup screens.
class AppColors {
  AppColors._();

  static const forest = Color(0xFF245B47);
  static const forestDark = Color(0xFF174634);
  static const sage = Color(0xFFE8F0E5);
  static const surface = Color(0xFFF7F9F5);
  static const ink = Color(0xFF234536);
  static const muted = Color(0xFF65766C);
  static const fieldFill = Color(0xFFFAFCF9);
  static const border = Color(0xFFE3EAE2);
}

/// Defaults for every widget that does not set its own style.
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.forest).copyWith(
    primary: AppColors.forest,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: AppColors.ink,
    surfaceTint: Colors.transparent,
  );

  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide(color: color, width: width),
      );

  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(18),
  );

  return ThemeData(
    colorScheme: scheme,
    primaryColor: AppColors.forest,
    scaffoldBackgroundColor: AppColors.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.sage,
      foregroundColor: AppColors.forest,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 19, vertical: 15),
      border: field(AppColors.border),
      enabledBorder: field(AppColors.border),
      focusedBorder: field(AppColors.forest, 1.4),
      errorBorder: field(Colors.redAccent),
      focusedErrorBorder: field(Colors.redAccent, 1.2),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.forest,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: buttonShape,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: buttonShape),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.forest,
      foregroundColor: Colors.white,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
    ),
  );
}
