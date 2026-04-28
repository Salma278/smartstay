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
    String? preferredLocation,
    String? roommatePreference,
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
      preferredLocation: preferredLocation,
      roommatePreference: roommatePreference,
      budget: budget,
    );
  }
}
