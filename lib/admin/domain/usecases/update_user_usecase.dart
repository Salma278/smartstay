import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class UpdateUserUseCase {
  const UpdateUserUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int userId, Map<String, dynamic> data) {
    return _repository.updateUser(userId, data);
  }
}
