import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetUserUseCase {
  const GetUserUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<Map<String, dynamic>> call(int userId) {
    return _repository.getUser(userId);
  }
}
