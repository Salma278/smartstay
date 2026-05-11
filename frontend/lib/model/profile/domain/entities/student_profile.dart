class StudentProfile {
  const StudentProfile({
    required this.id,
    required this.nom,
    required this.prenom,
    required this.email,
    this.username,
    this.phone,
    this.address,
    this.bio,
    this.university,
    this.universityId,
    this.universityName,
    this.universityLatitude,
    this.universityLongitude,
    this.faculty,
    this.preferences,
    this.duration,
    this.gender,
    this.cleanliness,
    this.budget,
    this.smoking = false,
    this.pets = false,
    this.photoUrl,
  });

  final int id;
  final String nom;
  final String prenom;
  final String email;
  final String? username;
  final String? phone;
  final String? address;
  final String? bio;
  final String? university;
  final int? universityId;
  final String? universityName;
  final double? universityLatitude;
  final double? universityLongitude;
  final String? faculty;
  final String? preferences;
  final String? duration;
  final String? gender;
  final String? cleanliness;
  final num? budget;
  final bool smoking;
  final bool pets;
  final String? photoUrl;

  String get fullName {
    final parts = [prenom.trim(), nom.trim()].where((part) => part.isNotEmpty);
    final value = parts.join(' ').trim();
    return value.isEmpty ? 'Utilisateur SmartStay' : value;
  }
}
