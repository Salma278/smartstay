import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class UpdateLogementUseCase {
  const UpdateLogementUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call(int logementId, Map<String, dynamic> data) {
    return _repository.updateLogement(logementId, data);
  }
}
