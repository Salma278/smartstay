import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/widgets/cards/property_card.dart';

Property _property({required double? campusDistanceKm}) {
  return Property(
    id: 'p1',
    logementId: 1,
    nom: 'Studio Test',
    type: 'studio',
    lieu: 'Kef',
    prix: 450,
    note: 4.2,
    imageUrl: '',
    description: 'desc',
    distance: 'distance 0.1 km',
    facilities: const ['wifi'],
    campusDistanceKm: campusDistanceKm,
  );
}

void main() {
  testWidgets('shows distance label as "de ta fac"', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 360,
              child: PropertyCard(
                property: _property(campusDistanceKm: 0.1),
                primaryColor: AppColors.primary,
                onFavoriteTap: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('de ta fac'), findsOneWidget);
  });
}
