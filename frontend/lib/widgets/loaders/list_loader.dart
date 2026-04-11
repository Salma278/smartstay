import 'package:flutter/material.dart';
import 'shimmer_loader.dart';

class ListLoader extends StatelessWidget {
  final int itemCount;

  const ListLoader({
    super.key,
    this.itemCount = 6,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(18),
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, __) {
        return const ShimmerLoader(height: 120);
      },
    );
  }
}
