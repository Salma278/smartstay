import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class BlockUserUseCase {
  const BlockUserUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int userId, bool blocked, {String? reason}) {
    return _repository.blockUser(userId, blocked, reason: reason);
  }
}
