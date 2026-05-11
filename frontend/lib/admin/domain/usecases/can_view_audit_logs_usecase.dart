/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class CanViewAuditLogsUseCase {
  const CanViewAuditLogsUseCase();

  // Point d'entree du use case: delegue l'operation au repository.
  bool call(AdminAccessProfile accessProfile) {
    return accessProfile.isActive && accessProfile.isSuperAdmin;
  }
}
