import 'package:flutter/material.dart';

import '../constants/app_color.dart';

class AppTheme {
  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      colorSchemeSeed: AppColors.seed,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.surfaceAlt,
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: AppColors.transparent,
        elevation: 0,
        foregroundColor: AppColors.titleDark,
      ),
    );
  }

  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      colorSchemeSeed: AppColors.seed,
      brightness: Brightness.dark,
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: AppColors.transparent,
        elevation: 0,
      ),
    );
  }
}

