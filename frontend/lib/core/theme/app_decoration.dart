import 'package:flutter/material.dart';

import '../constants/app_color.dart';

class AppDecoration {
  static LinearGradient authButtonGradient = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.authGradientStart, AppColors.authGradientEnd],
  );

  static List<BoxShadow> authButtonShadow = const [
    AppShadows.custom(
      color: AppColors.authShadow,
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
  ];

  static List<BoxShadow> cardShadow = const [
    AppShadows.custom(
      color: AppColors.hex14000000,
      blurRadius: 18,
      offset: Offset(0, 10),
    ),
  ];

  static OutlineInputBorder authBorder(Color color, {double width = 2}) {
    return OutlineInputBorder(
      borderRadius: AppRadius.circular(17),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
