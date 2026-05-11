import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/core/constants/app_color.dart';

class PropertyCard extends StatelessWidget {
  const PropertyCard({
    super.key,
    required this.property,
    required this.primaryColor,
    required this.onFavoriteTap,
    this.onTap,
  });

  final Property property;
  final Color primaryColor;
  final VoidCallback onFavoriteTap;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final imageUrl = property.imageUrls.isNotEmpty
        ? property.imageUrls.first
        : property.imageUrl;

    return Material(
      color: AppColors.transparent,
      child: InkWell(
        borderRadius: AppRadius.circular(26),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.circular(26),
            boxShadow: [
              AppShadows.custom(
                color: AppColors.black.withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 1.28,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(26),
                        ),
                        child: _PropertyCardImage(
                          imageUrl: imageUrl,
                          title: property.nom,
                          primaryColor: primaryColor,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Row(
                        children: [
                          Container(
                            padding: const AppSpacingInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.white.withValues(alpha: 0.95),
                              borderRadius: AppRadius.circular(999),
                            ),
                            child: Text(
                              property.type,
                              style: AppTextStyles.style(
                                color: primaryColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (property.availableNow) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const AppSpacingInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.hexFF111827.withValues(
                                  alpha: 0.84,
                                ),
                                borderRadius: AppRadius.circular(999),
                              ),
                              child: const Text(
                                'Disponible',
                                style: AppTextStyles.style(
                                  color: AppColors.white,
                                  fontSize: 11.3,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Material(
                        color: AppColors.white.withValues(alpha: 0.95),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onFavoriteTap,
                          child: Padding(
                            padding: const AppSpacingInsets.all(8),
                            child: Icon(
                              property.favorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: property.favorite
                                  ? AppColors.redAccent
                                  : primaryColor,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const AppSpacingInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.black.withValues(alpha: 0.46),
                          borderRadius: AppRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              color: AppColors.white,
                              size: 15,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                property.lieu,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const AppTextStyles.style(
                                  color: AppColors.white,
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: AppColors.hexFFFFC94D,
                            ),
                            const SizedBox(width: 3),
                            if (property.reviewCount > 0) ...[
                              Text(
                                property.note.toStringAsFixed(1),
                                style: const AppTextStyles.style(
                                  color: AppColors.white,
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '(${property.reviewCount})',
                                style: const AppTextStyles.style(
                                  color: AppColors.white70,
                                  fontSize: 11.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ] else
                              const Text(
                                'Nouveau',
                                style: AppTextStyles.style(
                                  color: AppColors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const AppSpacingInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      property.nom,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyles.style(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.hexFF111827,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      property.campusDistanceKm != null
                          ? 'À ${property.campusDistanceKm!.toStringAsFixed(1)} km de ta fac'
                          : 'Distance non disponible (coordonnées manquantes)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyles.style(
                        color: AppColors.hexFF6B7280,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${property.prix} dt',
                          style: const AppTextStyles.style(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: AppColors.hexFF111827,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Padding(
                          padding: AppSpacingInsets.only(bottom: 1),
                          child: Text(
                            '/ mois',
                            style: AppTextStyles.style(
                              fontSize: 12.5,
                              color: AppColors.hexFF6B7280,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PropertyCardImage extends StatelessWidget {
  const _PropertyCardImage({
    required this.imageUrl,
    required this.title,
    required this.primaryColor,
  });

  final String imageUrl;
  final String title;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final normalized = imageUrl.trim();
    if (normalized.startsWith('data:image/')) {
      final bytes = _decodeDataImage(normalized);
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) =>
              _PropertyImageFallback(title: title, primaryColor: primaryColor),
        );
      }
    }

    if (!_looksLikeRealImage(normalized)) {
      return _PropertyImageFallback(title: title, primaryColor: primaryColor);
    }

    return Image.network(
      normalized,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) =>
          _PropertyImageFallback(title: title, primaryColor: primaryColor),
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Stack(
          fit: StackFit.expand,
          children: [
            _PropertyImageFallback(title: title, primaryColor: primaryColor),
            Center(
              child: Container(
                width: 34,
                height: 34,
                padding: const AppSpacingInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                ),
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  bool _looksLikeRealImage(String url) {
    final value = url.trim().toLowerCase();
    if (value.isEmpty) return false;
    if (value.startsWith('data:image/')) return true;
    if (value.startsWith('http://') || value.startsWith('https://')) return true;

    final cleanValue = value.split('?').first.split('#').first;
    return cleanValue.endsWith('.jpg') ||
        cleanValue.endsWith('.jpeg') ||
        cleanValue.endsWith('.png') ||
        cleanValue.endsWith('.webp') ||
        cleanValue.endsWith('.gif');
  }

  Uint8List? _decodeDataImage(String value) {
    final comma = value.indexOf(',');
    if (comma <= 0 || comma >= value.length - 1) return null;
    try {
      return base64Decode(value.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }
}

class _PropertyImageFallback extends StatelessWidget {
  const _PropertyImageFallback({
    required this.title,
    required this.primaryColor,
  });

  final String title;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final initial = title.trim().isNotEmpty
        ? title.trim()[0].toUpperCase()
        : 'S';

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primaryColor.withValues(alpha: 0.16),
            primaryColor.withValues(alpha: 0.08),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -24,
            top: -24,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: AppColors.white.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: AppTextStyles.style(
                      color: primaryColor,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Photo indisponible',
                  style: AppTextStyles.style(
                    color: AppColors.hexFF1F2937,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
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
