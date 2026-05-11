import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/profile/domain/entities/student_profile.dart';

class ApiStudentProfileRepository {
  ApiStudentProfileRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<StudentProfile> fetchMyProfile() async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/etudiant/me')),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    return _parseProfile(data, fallbackEmail: session.email);
  }

  Future<StudentProfile> updateMyProfile({
    required String fullName,
    required String email,
    String? username,
    String? phone,
    String? university,
    int? universityId,
    String? universityName,
    double? universityLatitude,
    double? universityLongitude,
    String? faculty,
    String? address,
    String? bio,
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    final names = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final prenom = names.isNotEmpty ? names.first : '';
    final nom = names.length > 1 ? names.sublist(1).join(' ') : '';

    final userResponse = await http.put(
      Uri.parse(AppSetting.apiUrl('/auth/profile')),
      headers: _headers(session.token),
      body: jsonEncode({
        'email': email.trim(),
        'username': username?.trim(),
        'phone': phone?.trim(),
        'address': address?.trim(),
      }),
    );

    final userBody = _decodeBody(userResponse);
    _ensureSuccess(userResponse, userBody);

    final studentResponse = await http.put(
      Uri.parse(AppSetting.apiUrl('/etudiant/me')),
      headers: _headers(session.token),
      body: jsonEncode({
        'prenom': prenom,
        'nom': nom,
        'phone': phone?.trim(),
        'address': address?.trim(),
        'bio': bio?.trim(),
        'university': university?.trim(),
        'universityId': universityId,
        'universityName': universityName?.trim(),
        'universityLatitude': universityLatitude,
        'universityLongitude': universityLongitude,
        'faculty': faculty?.trim(),
      }),
    );

    final studentBody = _decodeBody(studentResponse);
    _ensureSuccess(studentResponse, studentBody);

    await _authRepository.saveSession(
      session.copyWith(
        email: email.trim(),
        username: username?.trim().isEmpty ?? true
            ? session.username
            : username!.trim(),
      ),
    );

    final data = studentBody['data'] as Map<String, dynamic>? ?? const {};
    return _parseProfile(
      data,
      fallbackEmail: email.trim(),
      fallbackUsername: username?.trim(),
    );
  }

  Map<String, String> _headers(String token) => {
    ...ApiAuthInterceptor.withAuthorization(
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      token: token,
    ),
  };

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
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/NavigatorScreen',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    final message =
        body['error']?.toString() ??
        body['message']?.toString() ??
        'Erreur serveur (${response.statusCode})';
    throw Exception(message);
  }

  StudentProfile _parseProfile(
    Map<String, dynamic> data, {
    required String fallbackEmail,
    String? fallbackUsername,
  }) {
    final user = data['user'] as Map<String, dynamic>? ?? const {};
    final photo = data['photo'] as Map<String, dynamic>? ?? const {};
    final universityRelation =
        data['universityRelation'] as Map<String, dynamic>? ??
        data['university'] as Map<String, dynamic>?;
    final rawPhotoUrl = photo['url']?.toString();

    return StudentProfile(
      id: _parseInt(data['id']),
      nom: data['nom']?.toString() ?? '',
      prenom: data['prenom']?.toString() ?? '',
      email: user['email']?.toString() ?? fallbackEmail,
      username: user['username']?.toString() ?? fallbackUsername,
      phone: data['phone']?.toString(),
      address: data['address']?.toString(),
      bio: data['bio']?.toString(),
      university: data['university']?.toString(),
      universityId: _parseIntOrNull(data['universityId']) ?? _parseIntOrNull(universityRelation?['id']),
      universityName:
          universityRelation?['name']?.toString() ??
          data['universityName']?.toString() ??
          data['university']?.toString(),
      universityLatitude: _parseDouble(
        universityRelation?['latitude'] ?? data['universityLatitude'],
      ),
      universityLongitude: _parseDouble(
        universityRelation?['longitude'] ?? data['universityLongitude'],
      ),
      faculty: data['faculty']?.toString(),
      preferences: data['preferences']?.toString(),
      duration: data['duration']?.toString(),
      gender: data['gender']?.toString(),
      cleanliness: data['cleanliness']?.toString(),
      budget: data['budget'] as num?,
      smoking: data['smoking'] == true,
      pets: data['pets'] == true,
      photoUrl: _absolutePhotoUrl(rawPhotoUrl),
    );
  }

  int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  int? _parseIntOrNull(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  double? _parseDouble(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  String? _absolutePhotoUrl(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }

    return '${AppSetting.baseUrl}${value.startsWith('/') ? '' : '/'}$value';
  }
}
