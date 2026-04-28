import 'package:flutter/material.dart';

import '../../core/constants/app_color.dart';

class ProfileCard extends StatelessWidget {
  final String name;
  final String username;
  final String role;
  final String? imagePath;
  final String? imageUrl;
  final String? headline;
  final String? supportingText;
  final bool verified;

  const ProfileCard({
    super.key,
    required this.name,
    required this.username,
    required this.role,
    this.imagePath,
    this.imageUrl,
    this.headline,
    this.supportingText,
    this.verified = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.fromLTRB(22, 24, 22, 24),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.circular(28),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 42,
            backgroundColor: AppColors.surfaceAlt,
            child: ClipOval(child: _buildAvatar()),
          ),
          const SizedBox(height: 14),
          Text(
            name,
            textAlign: TextAlign.center,
            style: const AppTextStyles.style(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            username,
            textAlign: TextAlign.center,
            style: const AppTextStyles.style(
              fontSize: 14.5,
              color: AppColors.textGrey,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const AppSpacingInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: AppRadius.circular(999),
            ),
            child: Text(
              role,
              style: const AppTextStyles.style(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (verified) ...[
            const SizedBox(height: 10),
            const Text(
              'Compte verifie',
              style: AppTextStyles.style(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAvatar() {
    final trimmedUrl = imageUrl?.trim();
    if (trimmedUrl != null && trimmedUrl.isNotEmpty) {
      return Image.network(
        trimmedUrl,
        width: 84,
        height: 84,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallbackAvatar(),
      );
    }

    final trimmedPath = imagePath?.trim();
    if (trimmedPath != null && trimmedPath.isNotEmpty) {
      return Image.asset(
        trimmedPath,
        width: 84,
        height: 84,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallbackAvatar(),
      );
    }

    return _fallbackAvatar();
  }

  Widget _fallbackAvatar() {
    return Container(
      width: 84,
      height: 84,
      color: AppColors.surfaceAlt,
      alignment: Alignment.center,
      child: const Icon(
        Icons.person_rounded,
        color: AppColors.primary,
        size: 40,
      ),
    );
  }
}
