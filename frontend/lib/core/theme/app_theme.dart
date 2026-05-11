//définit un thème clair et sombre réutilisable pour une application Flutter avec Material 3 et une configuration cohérente des couleurs et de l’AppBar.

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
  }//crée un thème clair pour l’application, en utilisant Material 3, une couleur de base définie dans AppColors, et une configuration spécifique pour l’AppBar (titre centré, fond transparent, pas d’ombre, et couleur de texte définie dans AppColors).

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
  }//crée un thème sombre pour l’application, en utilisant les mêmes paramètres que le thème clair, mais avec une luminosité sombre. L’AppBar a également un fond transparent et pas d’ombre, mais la couleur du texte n’est pas spécifiée, ce qui signifie qu’elle utilisera la couleur par défaut pour les thèmes sombres.
}
