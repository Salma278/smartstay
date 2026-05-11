import 'package:smartstay/model/profile/domain/entities/university_profile.dart';

class AccountProfile {
  const AccountProfile({
    required this.id,
    required this.email,
    required this.role,
    required this.displayName,
    this.username,
    this.phone,
    this.address,
    this.bio,
    this.university,
    this.universityId,
    this.universityProfile,
    this.universityName,
    this.universityLatitude,
    this.universityLongitude,
    this.faculty,
    this.budget,
    this.preferredLocation,
    this.roommatePreference,
    this.preferenceLifestyle,
    this.preferenceGender,
    this.preferenceLogementType,
    this.preferenceSmoker,
    this.agencyName,
    this.avatarUrl,
    this.verified = false,
  });

  final int id;
  final String email;
  final String role;
  final String displayName;
  final String? username;
  final String? phone;
  final String? address;
  final String? bio;
  final String? university;
  final int? universityId;
  final UniversityProfile? universityProfile;
  final String? universityName;
  final double? universityLatitude;
  final double? universityLongitude;
  final String? faculty;
  final num? budget;
  final String? preferredLocation;
  final String? roommatePreference;
  final String? preferenceLifestyle;
  final String? preferenceGender;
  final String? preferenceLogementType;
  final bool? preferenceSmoker;
  final String? agencyName;
  final String? avatarUrl;
  final bool verified;

  bool get isStudent => role.toLowerCase() == 'student';
  bool get isOwner => role.toLowerCase() == 'owner';

  String get roleLabel {
    if (isStudent) return 'Etudiant';
    if (isOwner) return 'Proprietaire';
    return role;
  }
}
