import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class DeleteColocationRequestUseCase {
  const DeleteColocationRequestUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int requestId) {
    return _repository.deleteColocationRequest(requestId);
  }
}
