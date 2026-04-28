import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class ApproveColocationRequestUseCase {
  const ApproveColocationRequestUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int requestId) {
    return _repository.approveColocationRequest(requestId);
  }
}
