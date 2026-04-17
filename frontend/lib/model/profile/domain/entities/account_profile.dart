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
    this.faculty,
    this.budget,
    this.preferredLocation,
    this.roommatePreference,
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
  final String? faculty;
  final num? budget;
  final String? preferredLocation;
  final String? roommatePreference;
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
