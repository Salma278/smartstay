import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

class GetAdminDashboardUseCase {
  const GetAdminDashboardUseCase(this._repository);

  final AdminManagementRepository _repository;

  Future<AdminDashboardData> call({
    String period = '7d',
    String? from,
    String? to,
  }) {
    return _repository.fetchDashboardData(period: period, from: from, to: to);
  }
}

