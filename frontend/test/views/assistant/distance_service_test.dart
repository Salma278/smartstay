import 'package:flutter_test/flutter_test.dart';
import 'package:smartstay/services/assistant/distance_service.dart';

void main() {
  const service = DistanceService();

  test('distance between same point is zero', () {
    final d = service.calculateDistanceKm(
      lat1: 36.8,
      lon1: 10.2,
      lat2: 36.8,
      lon2: 10.2,
    );
    expect(d, 0);
  });

  test('known distance is approximate', () {
    final d = service.calculateDistanceKm(
      lat1: 36.8065, // Tunis
      lon1: 10.1815,
      lat2: 36.5006, // Jendouba (approx)
      lon2: 8.7803,
    );
    expect(d, inInclusiveRange(120, 140));
  });

  test('proximity score thresholds', () {
    expect(service.calculateProximityScore(0.4), 25);
    expect(service.calculateProximityScore(1.0), 20);
    expect(service.calculateProximityScore(2.0), 15);
    expect(service.calculateProximityScore(5.0), 10);
    expect(service.calculateProximityScore(5.1), 0);
  });

  test('invalid coordinates handled safely', () {
    final d = service.calculateDistanceKm(
      lat1: 200,
      lon1: 10,
      lat2: 36.8,
      lon2: 10.2,
    );
    expect(d.isFinite, isFalse);
    expect(service.calculateProximityScore(d), 0);
  });
}
