import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetLogementUpdateRequestsUseCase {
  const GetLogementUpdateRequestsUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<Map<String, dynamic>> call({
    String? status,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getLogementUpdateRequests(
      status: status,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}
