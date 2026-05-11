import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class DeleteAdminColocationPostUseCase {
  const DeleteAdminColocationPostUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int postId, {required String reason}) {
    return _repository.deleteColocationPost(postId, reason: reason);
  }
}
