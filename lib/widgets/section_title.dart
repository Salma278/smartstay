import 'package:flutter/material.dart';

import '../core/constants/app_color.dart';

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? trailingText;

  const SectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.trailingText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const AppTextStyles.style(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const Spacer(),
            if (trailingText != null)
              Text(
                trailingText!,
                style: const AppTextStyles.style(
                  color: AppColors.textGrey,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(
            subtitle!,
            style: const AppTextStyles.style(
              fontSize: 14,
              color: AppColors.textGrey,
              height: 1.6,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}

