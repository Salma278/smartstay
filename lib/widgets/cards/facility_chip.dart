import 'package:flutter/material.dart';
import 'package:smartstay/widgets/cards/property_ui_constants.dart';
import 'package:smartstay/core/constants/app_color.dart';

class FacilityChip extends StatelessWidget {
  const FacilityChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.hexFFF1F4FF,
        borderRadius: AppRadius.circular(14),
      ),
      child: Text(
        label,
        style: const AppTextStyles.style(
          color: PropertyUiConstants.primaryColor,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      ),
    );
  }
}

