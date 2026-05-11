/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/repositories/admin_dashboard_repository.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class GetAdminDashboardDataUseCase {
  const GetAdminDashboardDataUseCase(this._repository);

  final AdminDashboardRepository _repository;

  // Point d'entree du use case: delegue l'operation au repository.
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
