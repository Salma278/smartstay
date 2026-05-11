/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class CreateAdminUseCase {
  const CreateAdminUseCase(this._repository);

  final AdminManagementRepository _repository;

  // Point d'entree du use case: delegue l'operation au repository.
  // Execute le use case puis retourne le resultat du repository.
  Future<void> call({
    required String username,
    required String email,
    required String password,
    required String zone,
    bool active = true,
  }) {
    return _repository.createAdmin(
      username: username,
      email: email,
      password: password,
      zone: zone,
      active: active,
    );
  }
}
