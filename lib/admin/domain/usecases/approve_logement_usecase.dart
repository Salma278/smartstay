import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class ApproveLogementUseCase {
  const ApproveLogementUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int logementId) {
    return _repository.approveLogement(logementId);
  }
}
