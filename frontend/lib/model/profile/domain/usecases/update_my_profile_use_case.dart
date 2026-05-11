import '../entities/account_profile.dart';
import '../repositories/account_repository.dart';

class UpdateMyProfileUseCase {
  const UpdateMyProfileUseCase(this._repository);

  final AccountRepository _repository;

  Future<AccountProfile> call({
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
  }) {
    return _repository.updateMyProfile(
      displayName: displayName,
      email: email,
      username: username,
      phone: phone,
      address: address,
      bio: bio,
      university: university,
      universityId: universityId,
      universityName: universityName,
      universityLatitude: universityLatitude,
      universityLongitude: universityLongitude,
      preferredLocation: preferredLocation,
      roommatePreference: roommatePreference,
      preferenceLifestyle: preferenceLifestyle,
      preferenceGender: preferenceGender,
      preferenceLogementType: preferenceLogementType,
      preferenceSmoker: preferenceSmoker,
      budget: budget,
    );
  }
}
