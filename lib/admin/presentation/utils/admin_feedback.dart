import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';

void showAdminSuccess(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: AppColors.hexFF15803D,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

void showAdminError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: AppColors.hexFFB91C1C,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

Widget buildAdminInlineError(String message) {
  return Container(
    width: double.infinity,
    margin: const AppSpacingInsets.all(14),
    padding: const AppSpacingInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.hexFFFFF1F2,
      borderRadius: AppRadius.circular(12),
      border: Border.all(color: AppColors.hexFFFDA4AF),
    ),
    child: Text(
      message,
      style: const AppTextStyles.style(
        color: AppColors.hexFFBE123C,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
