import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetReportsUseCase {
  const GetReportsUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<Map<String, dynamic>> call({
    String? status,
    String? type,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getReports(
      status: status,
      type: type,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}
