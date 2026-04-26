import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetLogementsUseCase {
  const GetLogementsUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<Map<String, dynamic>> call({
    String? city,
    String? moderationStatus,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getLogements(
      city: city,
      moderationStatus: moderationStatus,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}
