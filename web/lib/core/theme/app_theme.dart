import 'package:flutter/material.dart';

class AppColors {
  static const red = Color(0xFFD62828);
  static const darkRed = Color(0xFFA61B1B);
  static const yellow = Color(0xFFFFC928);
  static const lightYellow = Color(0xFFFFF4CC);
  static const background = Color(0xFFF8F8F8);
  static const white = Color(0xFFFFFFFF);
  static const text = Color(0xFF252525);
  static const muted = Color(0xFF777777);
  static const border = Color(0xFFEAEAEA);
  static const green = Color(0xFF2E9E5B);
  static const orange = Color(0xFFE8820C);
  static const blue = Color(0xFF2F6FDB);
}

/// Flat, border-based theme. No shadows anywhere.
class AppTheme {
  static const _radius = 6.0;

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.red, brightness: Brightness.light).copyWith(
      primary: AppColors.red,
      onPrimary: Colors.white,
      secondary: AppColors.yellow,
      onSecondary: AppColors.text,
      surface: AppColors.white,
      onSurface: AppColors.text,
      outline: AppColors.border,
      error: AppColors.red,
      surfaceTint: Colors.transparent,
    );
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(_radius), borderSide: BorderSide(color: c));
    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_radius), side: const BorderSide(color: AppColors.border));
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      shadowColor: Colors.transparent,
      dividerColor: AppColors.border,
      dividerTheme: const DividerThemeData(color: AppColors.border, space: 1, thickness: 1),
      textTheme: ThemeData.light().textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
      appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.white, elevation: 0, scrolledUnderElevation: 0, surfaceTintColor: Colors.transparent),
      cardTheme: CardThemeData(elevation: 0, color: AppColors.white, margin: EdgeInsets.zero, shape: shape),
      dialogTheme: DialogThemeData(
          elevation: 0, backgroundColor: AppColors.white, surfaceTintColor: Colors.transparent, shape: shape),
      popupMenuTheme: PopupMenuThemeData(
          elevation: 0, color: AppColors.white, surfaceTintColor: Colors.transparent, shape: shape),
      drawerTheme: const DrawerThemeData(
          elevation: 0, backgroundColor: AppColors.white, surfaceTintColor: Colors.transparent),
      snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          elevation: 0,
          width: 420,
          backgroundColor: AppColors.text,
          contentTextStyle: const TextStyle(color: Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: border(AppColors.border),
        enabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.red),
        errorBorder: border(AppColors.red),
        focusedErrorBorder: border(AppColors.darkRed),
        labelStyle: const TextStyle(color: AppColors.muted),
      ),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)))),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.text,
              side: const BorderSide(color: AppColors.border),
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)))),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: AppColors.red)),
      chipTheme: ChipThemeData(
          backgroundColor: AppColors.white,
          selectedColor: AppColors.lightYellow,
          side: const BorderSide(color: AppColors.border),
          elevation: 0,
          pressElevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius))),
      switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.all(Colors.white),
          trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? AppColors.red : AppColors.border),
          trackOutlineColor: WidgetStateProperty.all(Colors.transparent)),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.red),
    );
  }
}
