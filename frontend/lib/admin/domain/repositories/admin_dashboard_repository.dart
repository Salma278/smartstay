/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Contrats repository admin: definissent ce que la couche data doit fournir.
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

abstract class AdminDashboardRepository {
  // Execute cette etape metier puis retourne le resultat attendu.
  AdminDashboardData buildDashboardData({
    required List<AdminPropertyData> produits,
    required List<Map<String, dynamic>> publications,
  });
}
