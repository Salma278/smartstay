import 'package:smartstay/model/auth/domain/entities/auth_session.dart';

abstract class AdminAuthRepository {
  Future<AuthSession?> login({required String email, required String password});
}

