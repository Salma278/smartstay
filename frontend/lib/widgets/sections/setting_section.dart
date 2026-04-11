import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/main.dart';
import 'package:smartstay/views/settings/about_page.dart';
import 'package:smartstay/views/settings/help_page.dart';
import 'package:smartstay/views/settings/notification_page.dart';
import 'package:smartstay/views/settings/personal_info_page.dart';


class SettingsSection extends StatefulWidget {
  const SettingsSection({super.key});

  @override
  State<SettingsSection> createState() => _SettingsSectionState();
}

class _SettingsSectionState extends State<SettingsSection> {
  bool _isDark = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          ListTile(
            leading: Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.dark_mode_outlined,
                color: AppColors.primary,
              ),
            ),
            title: const Text(
              'Mode sombre',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            subtitle: Text(
              _isDark ? 'Activé' : 'Désactivé',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            trailing: Switch(
              value: _isDark,
              onChanged: (value) {
                setState(() => _isDark = value);
                MyApp.of(context)?.toggleTheme();
              },
              activeColor: AppColors.primary,
            ),
          ),
          const Divider(height: 12),

          _menuItem(
            context,
            icon: Icons.person_outline_rounded,
            title: 'Informations personnelles',
            page: const PersonalInfoPage(),
          ),
          _menuItem(
            context,
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            page: const NotificationsPage(),
          ),
          _menuItem(
            context,
            icon: Icons.help_outline_rounded,
            title: 'Aide et support',
            page: const HelpPage(),
          ),
          _menuItem(
            context,
            icon: Icons.info_outline_rounded,
            title: 'À propos',
            page: const AboutPage(),
          ),
        ],
      ),
    );
  }

  Widget _menuItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Widget page,
  }) {
    return ListTile(
      leading: Container(
        height: 38,
        width: 38,
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        size: 16,
        color: AppColors.textSecondary,
      ),
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));
      },
    );
  }
}
