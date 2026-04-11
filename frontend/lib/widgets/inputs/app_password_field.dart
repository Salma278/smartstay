import 'package:flutter/material.dart';
import 'package:smartstay/widgets/inputs/app_text_field.dart';


class AppPasswordField extends StatefulWidget {
  final TextEditingController? controller;
  final String hint;
  final String? Function(String?)? validator;

  const AppPasswordField({
    super.key,
    this.controller,
    required this.hint,
    this.validator,
  });

  @override
  State<AppPasswordField> createState() => _AppPasswordFieldState();
}

class _AppPasswordFieldState extends State<AppPasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: widget.controller,
      hint: widget.hint,
      prefixIcon: Icons.lock_rounded,
      obscureText: _obscure,
      validator: widget.validator,
      suffixIcon: IconButton(
        onPressed: () {
          setState(() => _obscure = !_obscure);
        },
        icon: Icon(
          _obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
          color: const Color(0xFF9CA3AF),
        ),
      ),
    );
  }
}
