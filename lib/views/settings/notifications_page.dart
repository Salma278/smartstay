import 'package:flutter/material.dart';

import '../../core/constants/app_color.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool pushNotif = true;
  bool emailNotif = true;
  bool newHousing = true;
  bool priceAlerts = false;
  bool messages = true;
  bool reservations = true;
  bool promotions = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Notifications'),
        centerTitle: true,
        backgroundColor: AppColors.background,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const AppSpacingInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'General',
              style: AppTextStyles.style(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            _switchCard(
              icon: Icons.notifications_active_outlined,
              title: 'Notifications push',
              subtitle: 'Recevoir des notifications sur votre appareil',
              value: pushNotif,
              onChanged: (v) => setState(() => pushNotif = v),
            ),
            const SizedBox(height: 10),
            _switchCard(
              icon: Icons.mail_outline_rounded,
              title: 'Notifications email',
              subtitle: 'Recevoir des notifications par email',
              value: emailNotif,
              onChanged: (v) => setState(() => emailNotif = v),
            ),
            const SizedBox(height: 20),
            const Text(
              'Categories',
              style: AppTextStyles.style(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            _switchCard(
              icon: Icons.home_work_outlined,
              title: 'Nouveaux logements',
              subtitle: 'Alertes pour les nouveaux logements disponibles',
              value: newHousing,
              onChanged: (v) => setState(() => newHousing = v),
            ),
            const SizedBox(height: 10),
            _switchCard(
              icon: Icons.trending_down_rounded,
              title: 'Alertes de prix',
              subtitle: 'Changements de prix sur vos favoris',
              value: priceAlerts,
              onChanged: (v) => setState(() => priceAlerts = v),
            ),
            const SizedBox(height: 10),
            _switchCard(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Messages',
              subtitle: 'Nouveaux messages des proprietaires',
              value: messages,
              onChanged: (v) => setState(() => messages = v),
            ),
            const SizedBox(height: 10),
            _switchCard(
              icon: Icons.calendar_today_outlined,
              title: 'Reservations',
              subtitle: 'Mises a jour sur vos reservations',
              value: reservations,
              onChanged: (v) => setState(() => reservations = v),
            ),
            const SizedBox(height: 10),
            _switchCard(
              icon: Icons.local_offer_outlined,
              title: 'Promotions',
              subtitle: 'Offres speciales et reductions',
              value: promotions,
              onChanged: (v) => setState(() => promotions = v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _switchCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(18),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: AppRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const AppTextStyles.style(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const AppTextStyles.style(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

