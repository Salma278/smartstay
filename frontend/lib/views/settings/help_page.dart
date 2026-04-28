import 'package:flutter/material.dart';

import '../../core/constants/app_color.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Aide et support'),
        centerTitle: true,
        backgroundColor: AppColors.background,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const AppSpacingInsets.all(18),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const AppSpacingInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.hexFF6D5EF8, AppColors.hexFF1EC8FF],
                ),
                borderRadius: AppRadius.circular(20),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.headset_mic_rounded,
                    color: AppColors.white,
                    size: 34,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "Besoin d'aide ?",
                    style: AppTextStyles.style(
                      color: AppColors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Notre equipe est disponible 24/7',
                    style: AppTextStyles.style(color: AppColors.white70),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: AppColors.primary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.circular(14),
                      ),
                    ),
                    child: const Text('Nous contacter'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _faqCard(),
            const SizedBox(height: 20),
            _contactCard(),
          ],
        ),
      ),
    );
  }

  Widget _faqCard() {
    final faqs = [
      'Comment reserver un logement ?',
      'Comment contacter un proprietaire ?',
      'Comment annuler une reservation ?',
      'Comment modifier mon profil ?',
      'Comment signaler un probleme ?',
    ];

    return Container(
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Questions frequentes',
            style: AppTextStyles.style(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ...faqs.map(
            (q) => ExpansionTile(
              tilePadding: AppSpacingInsets.zero,
              childrenPadding: AppSpacingInsets.zero,
              title: Text(
                q,
                style: const AppTextStyles.style(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              children: const [
                Padding(
                  padding: AppSpacingInsets.only(bottom: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Consultez les details ou contactez notre equipe pour plus d'aide.",
                      style: AppTextStyles.style(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactCard() {
    return Container(
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Column(
        children: [
          _ContactLine(
            icon: Icons.mail_outline_rounded,
            title: 'Email',
            value: 'support@smartstay.tn',
          ),
          SizedBox(height: 12),
          _ContactLine(
            icon: Icons.phone_outlined,
            title: 'Telephone',
            value: '+216 71 000 000',
          ),
          SizedBox(height: 12),
          _ContactLine(
            icon: Icons.language_rounded,
            title: 'Site web',
            value: 'www.smartstay.tn',
          ),
          SizedBox(height: 12),
          _ContactLine(
            icon: Icons.access_time_rounded,
            title: 'Horaires',
            value: 'Lun-Ven 8h-18h',
          ),
        ],
      ),
    );
  }
}

class _ContactLine extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _ContactLine({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: AppRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const AppTextStyles.style(
                color: AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const AppTextStyles.style(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
