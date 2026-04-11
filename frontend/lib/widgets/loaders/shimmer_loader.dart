import 'package:flutter/material.dart';

class ShimmerLoader extends StatelessWidget {
  final double height;
  final double width;
  final double radius;

  const ShimmerLoader({
    super.key,
    this.height = 100,
    this.width = double.infinity,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
