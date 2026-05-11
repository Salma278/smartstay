class UniversityProfile {
  const UniversityProfile({
    required this.id,
    required this.name,
    this.category,
    required this.city,
    required this.latitude,
    required this.longitude,
  });

  final int id;
  final String name;
  final String? category;
  final String city;
  final double latitude;
  final double longitude;
}
