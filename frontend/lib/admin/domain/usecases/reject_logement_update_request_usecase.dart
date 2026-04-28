import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class RejectLogementUpdateRequestUseCase {
  const RejectLogementUpdateRequestUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int requestId, {required String reason}) {
    return _repository.rejectLogementUpdateRequest(requestId, reason: reason);
  }
}
