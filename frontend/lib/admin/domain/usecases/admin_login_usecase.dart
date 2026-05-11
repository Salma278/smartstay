/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Use case admin: encapsule une action metier claire (une intention = une classe).
import 'package:smartstay/admin/domain/repositories/admin_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';

// Use case dedie: orchestre une action metier precise cote admin.
class AdminLoginUseCase {
  const AdminLoginUseCase(this._repository);

  final AdminAuthRepository _repository;

  // Point d'entree du use case: delegue l'operation au repository.
  // Execute le use case puis retourne le resultat du repository.
  Future<AuthSession?> call({required String email, required String password}) {
    return _repository.login(email: email, password: password);
  }
}
