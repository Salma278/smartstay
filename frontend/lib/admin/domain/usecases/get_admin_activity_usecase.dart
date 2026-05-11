/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class GetAdminActivityUseCase {
  const GetAdminActivityUseCase(this._repository);

  final AdminManagementRepository _repository;

  // Execute le use case puis retourne le resultat du repository.
  Future<Map<String, dynamic>> call({
    int page = 0,
    int pageSize = 25,
    String? action,
    String? status,
    String? targetType,
    int? adminUserId,
    String? adminZone,
    String? dateFrom,
    String? dateTo,
    String? search,
  }) {
    return _repository.getAuditLogs(
      page: page,
      pageSize: pageSize,
      action: action,
      status: status,
      targetType: targetType,
      adminUserId: adminUserId,
      adminZone: adminZone,
      dateFrom: dateFrom,
      dateTo: dateTo,
      search: search,
    );
  }
}
