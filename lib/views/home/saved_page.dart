import 'package:flutter/material.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_details_page.dart';
import 'package:smartstay/widgets/cards/property_card.dart';

import '../../core/constants/app_color.dart';
import '../navigation/navigator_screen.dart';

class SavedPage extends StatelessWidget {
  final List<Property> produits;
  final Future<void> Function(Property) onFavoriteTap;
  final Future<void> Function(Property property)? onPropertyOpened;

  const SavedPage({
    super.key,
    required this.produits,
    required this.onFavoriteTap,
    this.onPropertyOpened,
  });

  @override
  Widget build(BuildContext context) {
    final savedProperties = produits.where((p) => p.favorite).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(context),
            const SizedBox(height: 20),
            Expanded(
              child: savedProperties.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucun logement sauvegarde',
                        style: AppTextStyles.style(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  : Padding(
                      padding: const AppSpacingInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      child: GridView.builder(
                        itemCount: savedProperties.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 16,
                              childAspectRatio: 1.02,
                            ),
                        itemBuilder: (context, index) {
                          final property = savedProperties[index];

                          return PropertyCard(
                            property: property,
                            primaryColor: AppColors.primary,
                            onFavoriteTap: () => onFavoriteTap(property),
                            onTap: () {
                              onPropertyOpened?.call(property);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      DetailsPage(property: property),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: InkWell(
              borderRadius: AppRadius.circular(16),
              onTap: () {
                final navigatorScreen = NavigatorScreen.of(context);
                if (navigatorScreen != null) {
                  navigatorScreen.goToHome();
                  return;
                }
                Navigator.pushReplacementNamed(context, '/NavigatorScreen');
              },
              child: const Center(
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.textDark,
                  size: 20,
                ),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            'Saved',
            style: AppTextStyles.style(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _iconBox({required Widget child}) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.circular(16),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

