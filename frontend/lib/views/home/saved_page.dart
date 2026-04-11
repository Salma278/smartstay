import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/model/property.dart';
import 'package:smartstay/views/home/details_page.dart';
import 'package:smartstay/widgets/cards/property_card.dart';
import 'package:smartstay/widgets/empty_state.dart';

class SavedPage extends StatelessWidget {
  final List<Property> produits;
  final Function(Property) onFavoriteTap;

  const SavedPage({
    super.key,
    required this.produits,
    required this.onFavoriteTap,
  });

  @override
  Widget build(BuildContext context) {
    final savedProperties = produits.where((p) => p.favorite).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Saved"),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: savedProperties.isEmpty
          ? const EmptyState(
              icon: Icons.favorite_border_rounded,
              title: "Aucun logement sauvegardé",
              subtitle:
                  "Ajoute des logements aux favoris pour les retrouver ici.",
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: GridView.builder(
                itemCount: savedProperties.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.63,
                ),
                itemBuilder: (context, index) {
                  final property = savedProperties[index];

                  return PropertyCard(
                    property: property,
                    primaryColor: AppColors.primary,
                    onFavoriteTap: () => onFavoriteTap(property),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetailsPage(property: property),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
    );
  }
}
