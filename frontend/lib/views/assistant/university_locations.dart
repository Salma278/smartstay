/*
 * TUN (Assistant Frontend):
 * - Référentiel positions universités pour suggestions proches.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

class UniversityLocation {
  const UniversityLocation({
    required this.name,
    required this.city,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String city;
  final double latitude;
  final double longitude;
}

const List<UniversityLocation> kUniversityLocations = [
  UniversityLocation(
    name: 'ISI Kef',
    city: 'Kef',
    latitude: 36.1781,
    longitude: 8.7049,
  ),
  UniversityLocation(
    name: 'Université de Jendouba',
    city: 'Jendouba',
    latitude: 36.5006,
    longitude: 8.7803,
  ),
  UniversityLocation(
    name: 'Faculté des Sciences de Jendouba',
    city: 'Jendouba',
    latitude: 36.5034,
    longitude: 8.7762,
  ),
];

UniversityLocation? findUniversityLocationByName(String? raw) {
  final value = (raw ?? '').trim().toLowerCase();
  if (value.isEmpty) return null;
  for (final item in kUniversityLocations) {
    if (item.name.trim().toLowerCase() == value) return item;
  }
  return null;
}
