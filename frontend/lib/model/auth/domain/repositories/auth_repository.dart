import '../entities/auth_session.dart';

abstract class AuthRepository {
  Future<AuthSession?> getSavedSession();

  Future<AuthSession?> restoreSession();

  Future<void> saveSession(AuthSession session);

  Future<AuthSession?> signIn({
    required String email,
    required String password,
  });

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  });

  Future<bool> sendResetCode(String email);

  Future<bool> verifyResetCode({required String email, required String code});

  Future<bool> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });

  Future<void> clearSession();
}
