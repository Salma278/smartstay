import 'package:flutter/material.dart';
import 'package:smartstay/widgets/cards/app_card.dart';


class SectionCard extends StatelessWidget {
  final Widget child;

  const SectionCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return AppCard(radius: 24, padding: const EdgeInsets.all(16), child: child);
  }
}
