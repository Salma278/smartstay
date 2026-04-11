import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';

class RadioOptionList extends StatelessWidget {
  final List<String> options;
  final String? groupValue;
  final void Function(String?) onChanged;

  const RadioOptionList({
    super.key,
    required this.options,
    required this.groupValue,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: options.map((option) {
        return RadioListTile<String>(
          title: Text(option),
          value: option,
          groupValue: groupValue,
          activeColor: AppColors.primary,
          contentPadding: EdgeInsets.zero,
          onChanged: onChanged,
        );
      }).toList(),
    );
  }
}
