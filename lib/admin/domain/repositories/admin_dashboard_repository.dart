import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

abstract class AdminDashboardRepository {
  AdminDashboardData buildDashboardData({
    required List<AdminPropertyData> produits,
    required List<Map<String, dynamic>> publications,
  });
}

