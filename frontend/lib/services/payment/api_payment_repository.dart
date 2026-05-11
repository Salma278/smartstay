import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/model/payment/listing_payment_item.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';

class ApiPaymentRepository {
  ApiPaymentRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<List<ListingPaymentItem>> listMyPayments({String? status}) async {
    final token = await _token();
    final params = <String, String>{};
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }

    final response = await http.get(
      Uri.parse(
        AppSetting.apiUrl('/payments/my'),
      ).replace(queryParameters: params.isEmpty ? null : params),
      headers: _headers(token),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    final data = body['data'] as List<dynamic>? ?? const [];
    return data.whereType<Map<String, dynamic>>().map(_mapPayment).toList();
  }

  Future<Map<String, dynamic>> listAdminPayments({
    String? status,
    String? search,
    int page = 1,
    int pageSize = 25,
  }) async {
    final token = await _token();
    final params = <String, String>{'page': '$page', 'pageSize': '$pageSize'};
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final response = await http.get(
      Uri.parse(
        AppSetting.apiUrl('/admin/payments'),
      ).replace(queryParameters: params),
      headers: _headers(token),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    final data = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(_mapPayment)
        .toList();
    return {'data': data, 'meta': body['meta']};
  }

  Future<ListingPaymentItem> createCheckoutSession(int paymentId) async {
    final token = await _token();
    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/payments/$paymentId/checkout-session')),
      headers: _headers(token),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return _mapPayment(body['data'] as Map<String, dynamic>? ?? const {});
  }

  Future<ListingPaymentItem> syncPayment(
    int paymentId, {
    String? sessionId,
  }) async {
    final token = await _token();
    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/payments/$paymentId/sync')),
      headers: _headers(token),
      body: jsonEncode({'sessionId': sessionId}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return _mapPayment(body['data'] as Map<String, dynamic>? ?? const {});
  }

  Future<ListingPaymentItem> rejectMyPayment(
    int paymentId, {
    String? reason,
  }) async {
    final token = await _token();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/payments/$paymentId/reject')),
      headers: _headers(token),
      body: jsonEncode({'reason': reason?.trim()}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return _mapPayment(body['data'] as Map<String, dynamic>? ?? const {});
  }

  Future<void> rejectPayment(int paymentId, {required String reason}) async {
    final token = await _token();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/admin/payments/$paymentId/reject')),
      headers: _headers(token),
      body: jsonEncode({'reason': reason.trim()}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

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
    if (response.body.trim().isEmpty) return const {};
    final decoded = jsonDecode(response.body);
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  void _ensureSuccess(http.Response response, Map<String, dynamic> body) {
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/payments',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    final message =
        body['error']?.toString() ??
        body['message']?.toString() ??
        'Erreur serveur (${response.statusCode})';
    throw Exception(message);
  }

  ListingPaymentItem _mapPayment(Map<String, dynamic> item) {
    final logement = item['logement'] as Map<String, dynamic>? ?? const {};
    final owner = item['owner'] as Map<String, dynamic>? ?? const {};
    return ListingPaymentItem(
      id: _parseInt(item['id']),
      status: item['status']?.toString() ?? 'pending',
      amount: _parseDouble(item['amount']),
      currency: item['currency']?.toString() ?? 'tnd',
      propertyTitle: logement['title']?.toString() ?? 'Logement',
      propertyCity: logement['city']?.toString(),
      ownerName: owner['name']?.toString(),
      ownerEmail: owner['email']?.toString(),
      rejectionReason: item['rejectionReason']?.toString(),
      paidAt: DateTime.tryParse(item['paidAt']?.toString() ?? ''),
      checkoutUrl: item['checkoutUrl']?.toString(),
      sessionId: item['stripeCheckoutSessionId']?.toString(),
    );
  }

  int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}
