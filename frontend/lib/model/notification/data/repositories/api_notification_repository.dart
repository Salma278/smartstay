import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';
import 'package:smartstay/model/notification/domain/entities/notification_models.dart';

class ApiNotificationRepository {
  ApiNotificationRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<String> _token() async {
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

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) {
      return const {};
    }
    final decoded = jsonDecode(response.body);
    return decoded is Map<String, dynamic> ? decoded : const {};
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

  Future<int> unreadCount() async {
    final token = await _token();
    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/notifications/unread-count')),
      headers: _headers(token),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final value = data['unreadCount'];
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '0') ?? 0;
  }

  Future<List<NotificationItem>> listNotifications({int pageSize = 40}) async {
    final token = await _token();
    final uri = Uri.parse(AppSetting.apiUrl('/notifications')).replace(
      queryParameters: {
        'page': '1',
        'pageSize': '$pageSize',
        'sortBy': 'createdAt',
        'sortOrder': 'desc',
      },
    );
    final response = await http.get(uri, headers: _headers(token));
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    final list = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return list.map(NotificationItem.fromMap).toList();
  }

  Future<void> markAsRead(int notificationId) async {
    final token = await _token();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/notifications/$notificationId/read')),
      headers: _headers(token),
      body: jsonEncode({}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> markAllAsRead() async {
    final token = await _token();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/notifications/read-all')),
      headers: _headers(token),
      body: jsonEncode({}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> registerDeviceToken(String deviceToken) async {
    final token = await _token();
    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/notifications/device-token')),
      headers: _headers(token),
      body: jsonEncode({'deviceToken': deviceToken}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> unregisterDeviceToken(String deviceToken) async {
    final token = await _token();
    final response = await http.delete(
      Uri.parse(AppSetting.apiUrl('/notifications/device-token')),
      headers: _headers(token),
      body: jsonEncode({'deviceToken': deviceToken}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }
}
