import 'package:flutter/material.dart';

import '../../core/constants/app_color.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      margin: margin,
      padding: padding ?? AppSpacingInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: color ?? AppColors.card,
        borderRadius: AppRadius.circular(AppRadius.lg),
        boxShadow: const [AppShadows.sm],
      ),
      child: child,
    );

    if (onTap == null) return content;

    return Material(
      color: AppColors.transparent,
      child: InkWell(
        borderRadius: AppRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: content,
      ),
    );
  }
}
