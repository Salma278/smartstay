import 'package:smartstay/model/logement/domain/repositories/owner_listing_repository.dart';

class RequestDeleteListingInput {
  const RequestDeleteListingInput({
    required this.logementId,
    required this.reason,
    this.customReason,
  });

  final int logementId;
  final String reason;
  final String? customReason;
}

class RequestDeleteListingUseCase {
  const RequestDeleteListingUseCase(this._repository);

  final OwnerListingRepository _repository;

  Future<Map<String, dynamic>> call(RequestDeleteListingInput input) {
    return _repository.requestDeleteListing(
      logementId: input.logementId,
      reason: input.reason,
      customReason: input.customReason,
    );
  }
}
