import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetReviewsUseCase {
  const GetReviewsUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<Map<String, dynamic>> call({
    int? logementId,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getReviews(
      logementId: logementId,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}
