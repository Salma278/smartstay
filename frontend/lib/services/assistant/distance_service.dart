/*
 * TUN (Assistant Frontend):
 * - Calculs distance/proximité entre utilisateur et logements.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

import 'dart:math';

class DistanceService {
  const DistanceService();

  double calculateDistanceKm({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    if (!_isValidCoordinate(lat1, lon1) || !_isValidCoordinate(lat2, lon2)) {
      return double.infinity;
    }
    if (lat1 == lat2 && lon1 == lon2) {
      return 0;
    }

    const earthRadiusKm = 6371.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = pow(sin(dLat / 2), 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) * pow(sin(dLon / 2), 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusKm * c;
  }

  int calculateProximityScore(double distanceKm) {
    if (!distanceKm.isFinite || distanceKm < 0) return 0;
    if (distanceKm <= 0.5) return 25;
    if (distanceKm <= 1) return 20;
    if (distanceKm <= 2) return 15;
    if (distanceKm <= 5) return 10;
    return 0;
  }

  bool _isValidCoordinate(double lat, double lon) {
    return lat.isFinite &&
        lon.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lon >= -180 &&
        lon <= 180;
  }

  double _toRadians(double degree) => degree * pi / 180.0;
}
