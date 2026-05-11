import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/model/auth/domain/repositories/auth_repository.dart';

class ApiAuthRepository implements AuthRepository {
  static const _tokenKey = 'auth_token';
  static const _userIdKey = 'auth_user_id';
  static const _userEmailKey = 'auth_user_email';
  static const _userRoleKey = 'auth_user_role';
  static const _usernameKey = 'auth_username';

  @override
  Future<AuthSession?> signIn({
    required String email,
    required String password,
  }) async {
    late final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse(AppSetting.apiUrl('/auth/login')),
            headers: _jsonHeaders,
            body: jsonEncode({
              'identifier': email.trim(),
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw Exception(
        'Connexion très lente. Vérifie que le backend tourne et réessaie.',
      );
    } on SocketException {
      throw Exception(
        'Aucune connexion au serveur. Vérifie Internet, le Wi-Fi et que le backend est démarré.',
      );
    } on http.ClientException {
      throw Exception(
        'Impossible de joindre le serveur. Vérifie l’URL API et ta connexion.',
      );
    }

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final jwt = body['jwt']?.toString() ?? '';
    final user = body['user'] as Map<String, dynamic>? ?? const {};

    if (jwt.isEmpty || user.isEmpty) {
      throw Exception('Réponse de connexion invalide');
    }

    final session = AuthSession(
      token: jwt,
      userId: _parseInt(user['id']),
      email: user['email']?.toString() ?? email.trim(),
      userRole: user['user_role']?.toString() ?? 'student',
      username: user['username']?.toString(),
    );

    await _saveSession(session);
    return session;
  }

  @override
  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final trimmedName = name.trim();
    final parts = trimmedName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final prenom = parts.isNotEmpty ? parts.first : trimmedName;
    final nom = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/etudiant/register')),
      headers: _jsonHeaders,
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
        'prenom': prenom,
        'nom': nom,
      }),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return true;
  }

  @override
  Future<bool> sendResetCode(String email) async {
    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/auth/forgot-password')),
      headers: _jsonHeaders,
      body: jsonEncode({'email': email.trim()}),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return true;
  }

  @override
  Future<bool> verifyResetCode({
    required String email,
    required String code,
  }) async {
    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/auth/verify-reset-code')),
      headers: _jsonHeaders,
      body: jsonEncode({'email': email.trim(), 'code': code.trim()}),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return true;
  }

  @override
  Future<bool> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/auth/reset-password')),
      headers: _jsonHeaders,
      body: jsonEncode({
        'email': email.trim(),
        'code': code.trim(),
        'password': newPassword,
      }),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return true;
  }

  static Map<String, String> get _jsonHeaders => const {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  @override
  Future<AuthSession?> getSavedSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey)?.trim() ?? '';

    if (token.isEmpty) {
      return null;
    }

    return AuthSession(
      token: token,
      userId: prefs.getInt(_userIdKey) ?? 0,
      email: prefs.getString(_userEmailKey) ?? '',
      userRole: prefs.getString(_userRoleKey) ?? 'student',
      username: prefs.getString(_usernameKey),
    );
  }

  @override
  Future<AuthSession?> restoreSession() async {
    final savedSession = await getSavedSession();
    if (savedSession == null) {
      return null;
    }

    try {
      final response = await http.get(
        Uri.parse(AppSetting.apiUrl('/auth/me')),
        headers: {
          ..._jsonHeaders,
          'Authorization': 'Bearer ${savedSession.token}',
        },
      );

      final body = _decodeBody(response);
      if (response.statusCode == 401 || response.statusCode == 403) {
        await clearSession();
        return null;
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return savedSession;
      }

      final user = body['user'] as Map<String, dynamic>? ?? const {};
      final profile = body['profile'] as Map<String, dynamic>? ?? const {};
      final refreshedSession = savedSession.copyWith(
        userId: _parseInt(user['id']) == 0
            ? savedSession.userId
            : _parseInt(user['id']),
        email: user['email']?.toString() ?? savedSession.email,
        userRole:
            user['user_role']?.toString() ??
            profile['user_role']?.toString() ??
            savedSession.userRole,
        username: user['username']?.toString() ?? savedSession.username,
      );

      await _saveSession(refreshedSession);
      return refreshedSession;
    } catch (_) {
      return savedSession;
    }
  }

  @override
  Future<void> saveSession(AuthSession session) => _saveSession(session);

  @override
  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_userEmailKey);
    await prefs.remove(_userRoleKey);
    await prefs.remove(_usernameKey);
  }

  Future<void> notifyLogout() async {
    final session = await getSavedSession();
    final token = session?.token;
    if (token == null || token.trim().isEmpty) return;
    try {
      await http.post(
        Uri.parse(AppSetting.apiUrl('/auth/logout')),
        headers: {
          ..._jsonHeaders,
          'Authorization': 'Bearer $token',
        },
      );
    } catch (_) {
      // Best effort only.
    }
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) {
      return const {};
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return const {};
  }

  void _ensureSuccess(http.Response response, Map<String, dynamic> body) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    final message =
        body['error']?.toString() ??
        body['message']?.toString() ??
        'Erreur serveur (${response.statusCode})';
    throw Exception(message);
  }

  int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<void> _saveSession(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, session.token);
    await prefs.setInt(_userIdKey, session.userId);
    await prefs.setString(_userEmailKey, session.email);
    await prefs.setString(_userRoleKey, session.userRole);
    if (session.username != null && session.username!.trim().isNotEmpty) {
      await prefs.setString(_usernameKey, session.username!);
    } else {
      await prefs.remove(_usernameKey);
    }
  }
}
