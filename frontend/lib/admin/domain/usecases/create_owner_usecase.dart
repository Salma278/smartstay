/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class CreateOwnerUseCase {
  const CreateOwnerUseCase(this._repository);

  final AdminManagementRepository _repository;

  // Point d'entree du use case: delegue l'operation au repository.
  // Execute le use case puis retourne le resultat du repository.
  Future<void> call({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
    String? agencyName,
    String? address,
    String? ownerZone,
  }) {
    return _repository.createOwner(
      nom: nom,
      prenom: prenom,
      email: email,
      password: password,
      phone: phone,
      agencyName: agencyName,
      address: address,
      ownerZone: ownerZone,
    );
  }
}
