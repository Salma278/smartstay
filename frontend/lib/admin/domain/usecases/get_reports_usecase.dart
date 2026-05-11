/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class GetReportsUseCase {
  const GetReportsUseCase(this._repository);

  final AdminManagementRepository _repository;

  // Execute le use case puis retourne le resultat du repository.
  Future<Map<String, dynamic>> call({
    String? status,
    String? type,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) {
    return _repository.getReports(
      status: status,
      type: type,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}
