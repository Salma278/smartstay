import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/profile/data/models/grouped_universities_model.dart';
import 'package:smartstay/model/profile/data/models/university_model.dart';

class UniversityApiService {
  UniversityApiService({http.Client? client, ApiAuthRepository? authRepository})
    : _client = client,
      _authRepository = authRepository ?? ApiAuthRepository();

  final http.Client? _client;
  final ApiAuthRepository _authRepository;

  Future<List<UniversityModel>> fetchUniversities() async {
    return _fetch(path: '/universities');
  }

  Future<List<UniversityModel>> fetchUniversitiesByCity(String city) async {
    final encoded = Uri.encodeQueryComponent(city.trim());
    return _fetch(path: '/universities?city=$encoded');
  }

  Future<List<UniversityModel>> fetchUniversitiesByCategory(String category) async {
    final encoded = Uri.encodeQueryComponent(category.trim());
    return _fetch(path: '/universities?category=$encoded');
  }

  Future<GroupedUniversitiesModel> fetchGroupedUniversities() async {
    final token = await _requireToken();
    final response = await (_client ?? http.Client()).get(
      Uri.parse(AppSetting.apiUrl('/universities/grouped')),
      headers: _headers(token),
    );
    final body = _decodeBody(response);
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/profile',
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        body['error']?.toString() ??
            body['message']?.toString() ??
            'Erreur serveur (${response.statusCode})',
      );
    }

    return GroupedUniversitiesModel.fromJson(
      body['data'] as Map<String, dynamic>? ?? const {},
    );
  }

  Future<UniversityModel> fetchUniversityById(int id) async {
    final token = await _requireToken();
    final response = await (_client ?? http.Client())
        .get(Uri.parse(AppSetting.apiUrl('/universities/$id')), headers: _headers(token));
    final body = _decodeBody(response);
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/profile',
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        body['error']?.toString() ??
            body['message']?.toString() ??
            'Erreur serveur (${response.statusCode})',
      );
    }
    final data = body['data'] as Map<String, dynamic>? ?? const {};
    return UniversityModel.fromJson(data);
  }

  Future<List<UniversityModel>> _fetch({required String path}) async {
    final token = await _requireToken();
    // ignore: avoid_print
    print('UNIVERSITY_API_FETCH: $path');
    final response = await (_client ?? http.Client()).get(
      Uri.parse(AppSetting.apiUrl(path)),
      headers: _headers(token),
    );
    final body = _decodeBody(response);
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/profile',
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        body['error']?.toString() ??
            body['message']?.toString() ??
            'Erreur serveur (${response.statusCode})',
      );
    }
    final data = body['data'];
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(UniversityModel.fromJson)
        .toList(growable: false);
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) return const {};
    final decoded = jsonDecode(response.body);
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  Future<String> _requireToken() async {
    final session = await _authRepository.getSavedSession();
    if (session == null || session.token.trim().isEmpty) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    return session.token;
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
}
