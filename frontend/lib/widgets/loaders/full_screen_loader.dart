import 'package:flutter/material.dart';
import 'package:smartstay/widgets/loaders/app_loader.dart';


class FullScreenLoader extends StatelessWidget {
  final String? text;

  const FullScreenLoader({super.key, this.text});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black.withOpacity(0.2),
      body: Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLoader(size: 30),
              if (text != null) ...[
                const SizedBox(height: 12),
                Text(
                  text!,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
