//centralise proprement les styles (gradients, ombres et bordures) pour une UI Flutter cohérente et réutilisable.

import 'package:flutter/material.dart';

import '../constants/app_color.dart';

class AppDecoration {
  static LinearGradient authButtonGradient = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.authGradientStart, AppColors.authGradientEnd],
  );//un dégradé linéaire pour les boutons d’authentification, allant du coin supérieur gauche au coin inférieur droit, avec des couleurs définies dans AppColors.

  static List<BoxShadow> authButtonShadow = const [
    AppShadows.custom(
      color: AppColors.authShadow,
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
  ];//une liste d’ombres pour les boutons d’authentification, avec une couleur définie dans AppColors, un flou de 20 et un décalage de 8 pixels vers le bas.

  static List<BoxShadow> cardShadow = const [
    AppShadows.custom(
      color: AppColors.hex14000000,
      blurRadius: 18,
      offset: Offset(0, 10),
    ),
  ];//une liste d’ombres pour les cartes, avec une couleur semi-transparente, un flou de 18 et un décalage de 10 pixels vers le bas.

  static OutlineInputBorder authBorder(Color color, {double width = 2}) {
    return OutlineInputBorder(
      borderRadius: AppRadius.circular(17),
      borderSide: BorderSide(color: color, width: width),
    );
  }//une fonction qui retourne une bordure d’entrée personnalisée pour les champs d’authentification, avec une couleur et une largeur de bordure spécifiées, et un rayon de bordure de 17 pixels.
}
