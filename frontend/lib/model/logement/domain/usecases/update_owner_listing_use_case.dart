import 'package:smartstay/model/logement/domain/repositories/owner_listing_repository.dart';

class UpdateOwnerListingInput {
  const UpdateOwnerListingInput({required this.logementId, required this.data});

  final int logementId;
  final Map<String, dynamic> data;
}

class UpdateOwnerListingUseCase {
  const UpdateOwnerListingUseCase(this._repository);

  final OwnerListingRepository _repository;

  Future<Map<String, dynamic>> call(UpdateOwnerListingInput input) {
    return _repository.updateListing(
      logementId: input.logementId,
      data: input.data,
    );
  }
}
