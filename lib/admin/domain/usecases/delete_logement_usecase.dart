import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class DeleteLogementUseCase {
  const DeleteLogementUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int logementId, {String? reason}) {
    return _repository.deleteLogement(logementId, reason: reason);
  }
}
