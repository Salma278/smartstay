import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class DeleteUserUseCase {
  const DeleteUserUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int userId) {
    return _repository.deleteUser(userId);
  }
}
