import 'package:smartstay/admin/domain/enteties/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/repositories/admin_dashboard_repository.dart';
import 'package:smartstay/views/home/property.dart';

class GetAdminDashboardDataUseCase {
  const GetAdminDashboardDataUseCase(this._repository);

  final AdminDashboardRepository _repository;

  AdminDashboardData call({
    required List<Property> produits,
    required List<Map<String, dynamic>> publications,
  }) {
    return _repository.buildDashboardData(
      produits: produits,
      publications: publications,
    );
  }
}