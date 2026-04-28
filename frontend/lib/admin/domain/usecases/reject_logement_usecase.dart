import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class RejectLogementUseCase {
  const RejectLogementUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int logementId, {required String reason}) {
    return _repository.rejectLogement(logementId, reason: reason);
  }
}
