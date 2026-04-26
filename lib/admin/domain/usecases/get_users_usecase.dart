import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetUsersUseCase {
  const GetUsersUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<Map<String, dynamic>> call({
    String? role,
    bool? blocked,
    String? adminStatus,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getUsers(
      role: role,
      blocked: blocked,
      adminStatus: adminStatus,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}
