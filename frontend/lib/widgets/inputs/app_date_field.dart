import 'package:flutter/material.dart';
import 'package:smartstay/widgets/inputs/app_text_field.dart';


class AppDateField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final Future<void> Function() onTap;

  const AppDateField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: controller,
      hint: hint,
      prefixIcon: Icons.calendar_today_rounded,
      readOnly: true,
      onTap: onTap,
    );
  }
}
