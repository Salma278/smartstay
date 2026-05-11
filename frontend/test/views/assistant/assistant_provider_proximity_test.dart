import 'package:flutter_test/flutter_test.dart';
import 'package:smartstay/services/assistant/smart_logement_filter_service.dart';
import 'package:smartstay/views/home/property.dart';

Property _p({
  required int id,
  required String name,
  required String city,
  required double campusDistanceKm,
  double? lat,
  double? lon,
}) {
  return Property(
    id: 'p$id',
    logementId: id,
    nom: name,
    type: 'studio',
    lieu: city,
    prix: 450,
    note: 4.1,
    imageUrl: '',
    description: 'desc',
    distance: '${campusDistanceKm}km',
    facilities: const ['wifi'],
    campusDistanceKm: campusDistanceKm,
    latitude: lat,
    longitude: lon,
  );
}

void main() {
  test('detects proximity request "proche fac"', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'je veux logement proche fac a kef',
      properties: [
        _p(id: 1, name: 'A', city: 'Kef', campusDistanceKm: 0.9),
      ],
    );
    expect(result.handled, isTrue);
    expect(result.message, contains('proches'));
  });

  test('extracts maxDistanceKm from "a moins de 2 km"', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement proche ISI Kef a moins de 2 km',
      properties: [
        _p(id: 1, name: 'Near', city: 'Kef', campusDistanceKm: 1.2, lat: 36.1785, lon: 8.7052),
        _p(id: 2, name: 'Far', city: 'Kef', campusDistanceKm: 4.8, lat: 36.22, lon: 8.74),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.every((r) => (r.property.campusDistanceKm ?? 99) <= 2), isTrue);
  });

  test('ranks logements by distance when proximity intent is dominant', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement 9rib lel fac fi kef',
      properties: [
        _p(id: 1, name: 'Far', city: 'Kef', campusDistanceKm: 3.2),
        _p(id: 2, name: 'Near', city: 'Kef', campusDistanceKm: 0.7),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.first.property.nom, 'Near');
    expect(result.recommendations.first.shortReason, contains('Distance'));
  });

  test('includes distance metadata in recommendation reasons', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement proche universite kef',
      properties: [
        _p(id: 1, name: 'A', city: 'Kef', campusDistanceKm: 1.6),
      ],
    );
    expect(
      result.recommendations.first.reasons.any((r) => r.contains('distance')),
      isTrue,
    );
  });

  test('handles missing coordinates and distance info safely', () {
    final service = SmartLogementFilterService();
    final property = Property(
      id: 'p1',
      logementId: 1,
      nom: 'NoCoord',
      type: 'studio',
      lieu: 'Kef',
      prix: 420,
      note: 4.0,
      imageUrl: '',
      description: 'desc',
      distance: 'n/a',
      facilities: const ['wifi'],
    );
    final result = service.handle(
      text: 'logement proche fac fi kef',
      properties: [property],
    );
    expect(result.handled, isTrue);
    expect(result.message, contains('Ajoute ta fac dans ton profil'));
  });

  test('distance uses university coordinates when provided', () {
    final service = SmartLogementFilterService();
    final near = _p(
      id: 1,
      name: 'Near Fac',
      city: 'Kef',
      campusDistanceKm: 5.0,
      lat: 36.1782,
      lon: 8.7050,
    );
    final far = _p(
      id: 2,
      name: 'Far Fac',
      city: 'Kef',
      campusDistanceKm: 0.2,
      lat: 36.24,
      lon: 8.79,
    );
    final result = service.handle(
      text: 'logement 9rib lel fac fi kef',
      properties: [far, near],
      userUniversityCoords: (36.1781, 8.7049),
    );
    expect(result.handled, isTrue);
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.first.property.nom, 'Near Fac');
  });
}
