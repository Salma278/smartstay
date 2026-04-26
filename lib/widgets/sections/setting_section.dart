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
      padding: const AppSpacingInsets.all(18),
      decoration: BoxDecoration(
        // ignore: deprecated_member_use
        color: AppColors.white.withValues(alpha: 0.88),
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: [
          AppShadows.custom(
            // ignore: deprecated_member_use
            color: AppColors.black.withValues(alpha: 0.025),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.tune_rounded, size: 18, color: AppColors.primary),
              SizedBox(width: 8),
              Text(
                'Compte & preferences',
                style: AppTextStyles.style(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Retrouve ici les reglages utiles pour gerer ton compte SmartStay.',
            style: AppTextStyles.style(
              color: AppColors.textGrey,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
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

