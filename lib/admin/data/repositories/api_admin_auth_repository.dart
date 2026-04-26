import 'package:smartstay/admin/domain/repositories/admin_auth_repository.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';

class ApiAdminAuthRepository implements AdminAuthRepository {
  ApiAdminAuthRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  @override
  Future<AuthSession?> login({
    required String email,
    required String password,
  }) {
    return _authRepository.signIn(email: email, password: password);
  }
}

