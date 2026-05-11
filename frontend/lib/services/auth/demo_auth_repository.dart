import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/model/auth/domain/repositories/auth_repository.dart';

class DemoAuthRepository implements AuthRepository {
  static const _adminEmail = 'admin@gmail.com';
  static const _adminPassword = 'admin123';
  AuthSession? _session;

  @override
  Future<AuthSession?> getSavedSession() async => _session;

  @override
  Future<AuthSession?> restoreSession() async => _session;

  @override
  Future<void> saveSession(AuthSession session) async {
    _session = session;
  }

  @override
  Future<AuthSession?> signIn({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));

    if (email.isEmpty || password.isEmpty) return null;

    if (email == _adminEmail && password == _adminPassword) {
      _session = const AuthSession(
        token: 'demo-admin-token',
        userId: 1,
        email: _adminEmail,
        userRole: 'admin',
        username: 'admin',
      );
      return _session;
    }

    _session = AuthSession(
      token: 'demo-user-token',
      userId: 2,
      email: email,
      userRole: 'student',
      username: email.split('@').first,
    );
    return _session;
  }

  @override
  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return name.trim().isNotEmpty &&
        email.trim().isNotEmpty &&
        password.trim().isNotEmpty;
  }

  @override
  Future<bool> sendResetCode(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return email.trim().isNotEmpty;
  }

  @override
  Future<bool> verifyResetCode({
    required String email,
    required String code,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return email.trim().isNotEmpty && code.trim().length == 6;
  }

  @override
  Future<bool> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return email.trim().isNotEmpty &&
        code.trim().length == 6 &&
        newPassword.trim().isNotEmpty;
  }

  @override
  Future<void> clearSession() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _session = null;
  }
}
