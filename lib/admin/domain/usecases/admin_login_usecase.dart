import 'package:smartstay/admin/domain/repositories/admin_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';

class AdminLoginUseCase {
  const AdminLoginUseCase(this._repository);

  final AdminAuthRepository _repository;

  Future<AuthSession?> call({required String email, required String password}) {
    return _repository.login(email: email, password: password);
  }
}

