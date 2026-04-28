import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class CreateAdminUseCase {
  const CreateAdminUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<void> call({
    required String username,
    required String email,
    required String password,
    required String zone,
    bool active = true,
  }) {
    return _repository.createAdmin(
      username: username,
      email: email,
      password: password,
      zone: zone,
      active: active,
    );
  }
}
