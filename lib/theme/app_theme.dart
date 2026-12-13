import 'package:flutter/material.dart';

/// Forest green and amber, taken from the design used across the app.
class AppColors {
  AppColors._();

  static const primary = Color(0xFF235844);
  static const accent = Color(0xFFEBC579);
  static const primaryDark = Color(0xFF14342A);
  static const tint = Color(0xFFE8F0E5);
  static const surface = Color(0xFFF8F9F5);
  static const ink = Color(0xFF1F2933);
  static const muted = Color(0xFF6B7280);
  static const fieldFill = Color(0xFFFBFCF9);
  static const border = Color(0xFFE2E9E0);
}

/// Deep green behind the gold logo.
const brandBackdrop = BoxDecoration(
  gradient: RadialGradient(
    center: Alignment(0, -0.35),
    radius: 1.1,
    colors: [Color(0xFF1F4F3D), Color(0xFF0B1C15)],
  ),
);

/// Defaults for every widget that does not set its own style.
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.primary).copyWith(
    primary: AppColors.primary,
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
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    colorScheme: scheme,
    primaryColor: AppColors.primary,
    scaffoldBackgroundColor: AppColors.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.tint,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.fieldFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 19, vertical: 15),
      border: field(AppColors.border),
      enabledBorder: field(AppColors.border),
      focusedBorder: field(AppColors.primary, 1.4),
      errorBorder: field(Colors.redAccent),
      focusedErrorBorder: field(Colors.redAccent, 1.2),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: buttonShape,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: buttonShape),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
    ),
  );
}
