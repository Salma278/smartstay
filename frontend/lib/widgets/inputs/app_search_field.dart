import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';


class AppSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final VoidCallback? onFilterTap;
  final VoidCallback? onChangedClear;
  final void Function(String)? onChanged;

  const AppSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onFilterTap,
    this.onChangedClear,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: Colors.grey.shade400,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(Icons.search_rounded, color: Colors.grey.shade500),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 18),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (controller.text.isNotEmpty)
                IconButton(
                  onPressed: onChangedClear,
                  icon: Icon(Icons.close_rounded, color: Colors.grey.shade500),
                ),
              if (onFilterTap != null)
                GestureDetector(
                  onTap: onFilterTap,
                  child: Container(
                    margin: const EdgeInsets.only(right: 10),
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F4FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
