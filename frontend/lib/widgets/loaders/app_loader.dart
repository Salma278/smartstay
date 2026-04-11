import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';


class AppLoader extends StatelessWidget {
  final double size;

  const AppLoader({super.key, this.size = 26});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size,
      width: size,
      child: const CircularProgressIndicator(
        strokeWidth: 2.5,
        color: AppColors.primary,
      ),
    );
  }
}
