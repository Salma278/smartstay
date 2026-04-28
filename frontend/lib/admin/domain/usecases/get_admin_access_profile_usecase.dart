import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetAdminAccessProfileUseCase {
  const GetAdminAccessProfileUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<AdminAccessProfile> call() {
    return _repository.fetchAccessProfile();
  }
}
