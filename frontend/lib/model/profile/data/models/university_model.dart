class UniversityModel {
  const UniversityModel({
    required this.id,
    required this.name,
    required this.category,
    required this.city,
    required this.latitude,
    required this.longitude,
  });

  final int id;
  final String name;
  final String category;
  final String city;
  final double latitude;
  final double longitude;

  factory UniversityModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] is int ? json['id'] as int : int.parse('${json['id']}');
    final name = (json['name'] ?? '').toString();
    final category = (json['category'] ?? 'university').toString();
    final city = (json['city'] ?? '').toString();
    final latitude = (json['latitude'] is num)
        ? (json['latitude'] as num).toDouble()
        : double.parse('${json['latitude']}');
    final longitude = (json['longitude'] is num)
        ? (json['longitude'] as num).toDouble()
        : double.parse('${json['longitude']}');
    return UniversityModel(
      id: id,
      name: name,
      category: category,
      city: city,
      latitude: latitude,
      longitude: longitude,
    );
  }
}
