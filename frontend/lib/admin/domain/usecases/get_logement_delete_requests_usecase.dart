import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetLogementDeleteRequestsUseCase {
  const GetLogementDeleteRequestsUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<Map<String, dynamic>> call({
    String? status,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getLogementDeleteRequests(
      status: status,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}
