import 'package:smartstay/model/logement/domain/repositories/owner_listing_repository.dart';

class FetchMyListingsUseCase {
  const FetchMyListingsUseCase(this._repository);

  final OwnerListingRepository _repository;

  Future<List<Map<String, dynamic>>> call() {
    return _repository.fetchMyListings();
  }
}
