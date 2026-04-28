import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class ApproveLogementUpdateRequestUseCase {
  const ApproveLogementUpdateRequestUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int requestId) {
    return _repository.approveLogementUpdateRequest(requestId);
  }
}
