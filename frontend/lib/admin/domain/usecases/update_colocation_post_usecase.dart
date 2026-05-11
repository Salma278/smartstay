import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class UpdateAdminColocationPostUseCase {
  const UpdateAdminColocationPostUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int postId, Map<String, dynamic> data) {
    return _repository.updateColocationPost(postId, data);
  }
}
