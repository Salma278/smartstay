import 'package:flutter/material.dart';
import 'package:smartstay/core/model/property.dart';
import '../../core/constants/app_color.dart';
import '../cards/property_card.dart';

class PropertyList extends StatelessWidget {
  final List<Property> properties;
  final Function(Property) onFavoriteTap;
  final Function(Property) onPropertyTap;

  const PropertyList({
    super.key,
    required this.properties,
    required this.onFavoriteTap,
    required this.onPropertyTap,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: properties.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 16,
        childAspectRatio: 0.63,
      ),
      itemBuilder: (context, index) {
        final property = properties[index];
        return PropertyCard(
          property: property,
          primaryColor: AppColors.primary,
          onFavoriteTap: () => onFavoriteTap(property),
          onTap: () => onPropertyTap(property),
        );
      },
    );
  }
}
