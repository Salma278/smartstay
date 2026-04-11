import 'package:flutter/material.dart';
import 'shimmer_loader.dart';

class GridLoader extends StatelessWidget {
  final int itemCount;

  const GridLoader({
    super.key,
    this.itemCount = 6,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(18),
      itemCount: itemCount,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 16,
        childAspectRatio: 0.63,
      ),
      itemBuilder: (_, __) {
        return const ShimmerLoader();
      },
    );
  }
}
