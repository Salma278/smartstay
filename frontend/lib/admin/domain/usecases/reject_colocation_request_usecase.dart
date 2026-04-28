import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class RejectColocationRequestUseCase {
  const RejectColocationRequestUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int requestId, {required String reason}) {
    return _repository.rejectColocationRequest(requestId, reason: reason);
  }
}
