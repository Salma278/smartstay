import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/repositories/admin_dashboard_repository.dart';

class GetAdminDashboardDataUseCase {
  const GetAdminDashboardDataUseCase(this._repository);

  final AdminDashboardRepository _repository;

  AdminDashboardData call({
    required List<AdminPropertyData> produits,
    required List<Map<String, dynamic>> publications,
  }) {
    return _repository.buildDashboardData(
      produits: produits,
      publications: publications,
    );
  }
}

