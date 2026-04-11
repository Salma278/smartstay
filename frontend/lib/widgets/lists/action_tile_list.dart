import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';

class ActionTileList extends StatelessWidget {
  final List<ActionTileItem> items;

  const ActionTileList({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(items.length, (index) {
        final item = items[index];

        return Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(item.icon, color: AppColors.primary),
              title: Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: item.subtitle != null ? Text(item.subtitle!) : null,
              trailing:
                  item.trailing ??
                  const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: item.onTap,
            ),
            if (index != items.length - 1) const Divider(height: 1),
          ],
        );
      }),
    );
  }
}

class ActionTileItem {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  ActionTileItem({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.trailing,
  });
}
