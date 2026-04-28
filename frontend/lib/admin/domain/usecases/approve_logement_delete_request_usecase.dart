import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class ApproveLogementDeleteRequestUseCase {
  const ApproveLogementDeleteRequestUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int requestId) {
    return _repository.approveLogementDeleteRequest(requestId);
  }
}
