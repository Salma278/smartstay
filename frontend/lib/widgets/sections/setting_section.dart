import 'package:flutter/material.dart';

import '../../core/constants/app_color.dart';
import '../cards/menu_card.dart';

class SettingsSection extends StatelessWidget {
  final VoidCallback? onPersonalInfoTap;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onHelpTap;
  final VoidCallback? onChangePasswordTap;
  final bool showChangePassword;

  const SettingsSection({
    super.key,
    this.onPersonalInfoTap,
    this.onNotificationsTap,
    this.onHelpTap,
    this.onChangePasswordTap,
    this.showChangePassword = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          MenuCard(
            icon: Icons.person_outline_rounded,
            title: 'Personal Information',
            subtitle: 'View your account details',
            onTap: onPersonalInfoTap ?? () {},
          ),
          const SizedBox(height: 12),
          MenuCard(
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            subtitle: 'Manage notification preferences',
            onTap: onNotificationsTap ?? () {},
          ),
          const SizedBox(height: 12),
          if (showChangePassword) ...[
            MenuCard(
              icon: Icons.lock_outline_rounded,
              title: 'Change Password',
              subtitle: 'Update your security credentials',
              onTap: onChangePasswordTap ?? () {},
            ),
            const SizedBox(height: 12),
          ],
          MenuCard(
            icon: Icons.help_outline_rounded,
            title: 'Help & Support',
            subtitle: 'Find help and contact support',
            onTap: onHelpTap ?? () {},
          ),
        ],
      ),
    );
  }
}
