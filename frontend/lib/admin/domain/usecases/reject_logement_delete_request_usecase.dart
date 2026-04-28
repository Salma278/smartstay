import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class RejectLogementDeleteRequestUseCase {
  const RejectLogementDeleteRequestUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int requestId, {required String reason}) {
    return _repository.rejectLogementDeleteRequest(requestId, reason: reason);
  }
}
