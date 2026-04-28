import 'package:flutter/material.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';

import '../../core/constants/app_color.dart';

class ProfileDetailsPage extends StatelessWidget {
  const ProfileDetailsPage({
    super.key,
    required this.profile,
    required this.roleLabel,
  });

  final AccountProfile profile;
  final String roleLabel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textDark),
        title: const Text(
          'Mes informations',
          style: AppTextStyles.style(
            color: AppColors.textDark,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, (1 - value) * 18),
              child: child,
            ),
          );
        },
        child: ListView(
          padding: const AppSpacingInsets.fromLTRB(16, 14, 16, 24),
          children: [
            _SectionCard(
              title: 'Profile details',
              children: [
                _InfoTile(
                  icon: Icons.person_outline_rounded,
                  label: 'Name',
                  value: profile.displayName,
                ),
                _InfoTile(
                  icon: Icons.alternate_email_rounded,
                  label: 'Email',
                  value: profile.email,
                ),
                _InfoTile(
                  icon: Icons.call_outlined,
                  label: 'Phone',
                  value: _orFallback(profile.phone),
                ),
                _InfoTile(
                  icon: Icons.location_on_outlined,
                  label: 'Address',
                  value: _orFallback(profile.address),
                ),
                _InfoTile(
                  icon: Icons.info_outline_rounded,
                  label: 'Bio',
                  value: _orFallback(profile.bio),
                  multiline: true,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: 'Owner details',
              children: [
                _InfoTile(
                  icon: Icons.business_outlined,
                  label: 'Agency',
                  value: profile.isOwner
                      ? _orFallback(profile.agencyName, profile.displayName)
                      : 'Non applicable',
                ),
                _InfoTile(
                  icon: Icons.call_outlined,
                  label: 'Phone',
                  value: _orFallback(profile.phone),
                ),
                _InfoTile(
                  icon: Icons.place_outlined,
                  label: 'Address',
                  value: _orFallback(profile.address),
                ),
                _InfoTile(
                  icon: Icons.verified_user_outlined,
                  label: 'Verification',
                  value: profile.verified
                      ? 'Compte verifie'
                      : 'Verification en attente',
                ),
                _InfoTile(
                  icon: Icons.description_outlined,
                  label: 'Description',
                  value: _orFallback(profile.bio),
                  multiline: true,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SectionCard(
              title: 'Role',
              children: [
                _InfoTile(
                  icon: Icons.badge_outlined,
                  label: 'Statut',
                  value: roleLabel,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _orFallback(String? value, [String fallback = 'A renseigner']) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return fallback;
    }
    return trimmed;
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadius.circular(18),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const AppTextStyles.style(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.multiline = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool multiline;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const AppSpacingInsets.only(bottom: 8),
      padding: const AppSpacingInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: AppRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: multiline
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: AppColors.textGrey),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const AppTextStyles.style(
                    color: AppColors.textGrey,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: AppTextStyles.style(
                    color: AppColors.textDark,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    height: multiline ? 1.45 : 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
