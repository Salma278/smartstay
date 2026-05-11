/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class RejectLogementDeleteRequestUseCase {
  const RejectLogementDeleteRequestUseCase(this._repository);

  final AdminManagementRepository _repository;

  // Point d'entree du use case: delegue l'operation au repository.
  // Execute le use case puis retourne le resultat du repository.
  Future<void> call(int requestId, {required String reason}) {
    return _repository.rejectLogementDeleteRequest(requestId, reason: reason);
  }
}
