/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class GetUsersUseCase {
  const GetUsersUseCase(this._repository);

  final AdminManagementRepository _repository;

  // Execute le use case puis retourne le resultat du repository.
  Future<Map<String, dynamic>> call({
    String? role,
    bool? blocked,
    String? adminStatus,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getUsers(
      role: role,
      blocked: blocked,
      adminStatus: adminStatus,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}
