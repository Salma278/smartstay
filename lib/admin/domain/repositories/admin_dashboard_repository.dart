import 'package:smartstay/admin/domain/enteties/admin_dashboard_data.dart';
import 'package:smartstay/views/home/property.dart';

abstract class AdminDashboardRepository {
  AdminDashboardData buildDashboardData({
    required List<Property> produits,
    required List<Map<String, dynamic>> publications,
  });
}