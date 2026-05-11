import 'dart:typed_data';

import '../entities/account_profile.dart';

abstract class AccountRepository {
  Future<AccountProfile> fetchMyProfile();

  Future<AccountProfile> updateMyProfile({
    required String displayName,
    required String email,
    String? username,
    String? phone,
    String? address,
    String? bio,
    String? university,
    int? universityId,
    String? universityName,
    double? universityLatitude,
    double? universityLongitude,
    String? preferredLocation,
    String? roommatePreference,
    String? preferenceLifestyle,
    String? preferenceGender,
    String? preferenceLogementType,
    bool? preferenceSmoker,
    num? budget,
  });

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<AccountProfile> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileName,
    String? mimeType,
  });
}
