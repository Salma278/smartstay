/*
 * Repository auth admin:
 * ya3mel delegation vers auth repository principal pour login admin.
 */
import 'package:smartstay/admin/domain/repositories/admin_auth_repository.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';

class ApiAdminAuthRepository implements AdminAuthRepository {
  ApiAdminAuthRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  // Reuse du flux d'auth existant.
  final ApiAuthRepository _authRepository;

  @override
  Future<AuthSession?> login({
    required String email,
    required String password,
  }) {
    return _authRepository.signIn(email: email, password: password);
  }
}
