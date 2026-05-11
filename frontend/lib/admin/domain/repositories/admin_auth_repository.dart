/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Contrats repository admin: definissent ce que la couche data doit fournir.
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';

abstract class AdminAuthRepository {
  // Execute cette etape metier puis retourne le resultat attendu.
  Future<AuthSession?> login({required String email, required String password});
}
