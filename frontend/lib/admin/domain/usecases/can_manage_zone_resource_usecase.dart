/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class CanManageZoneResourceUseCase {
  const CanManageZoneResourceUseCase();

  // Point d'entree du use case: delegue l'operation au repository.
  bool call({required AdminAccessProfile accessProfile, String? resourceZone}) {
    if (!accessProfile.isActive) {
      return false;
    }
    if (accessProfile.isSuperAdmin) {
      return true;
    }

    final adminZone = accessProfile.adminZone?.trim().toLowerCase() ?? '';
    if (adminZone.isEmpty) {
      return false;
    }

    final normalizedResourceZone = resourceZone?.trim().toLowerCase() ?? '';
    if (normalizedResourceZone.isEmpty) {
      return false;
    }

    return adminZone == normalizedResourceZone;
  }
}
