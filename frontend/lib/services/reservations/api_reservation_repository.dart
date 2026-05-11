import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/model/reservations/domain/entities/payment_checkout_session.dart';
import 'package:smartstay/model/reservations/domain/entities/visit_slots_suggestion.dart';
import 'package:smartstay/model/reservations/domain/repositories/reservation_repository.dart';

import 'package:smartstay/model/reservations/domain/entities/reservation_item.dart';

class ApiReservationRepository implements ReservationRepository {
  ApiReservationRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  @override
  Future<List<ReservationItem>> fetchMyReservations() async {
    return _fetchReservations('/reservations/my-reservations?pageSize=100');
  }

  @override
  Future<List<ReservationItem>> fetchMyBookings({int? userId}) async {
    final queryUser = userId != null ? '&userId=$userId' : '';
    return _fetchReservations('/bookings?pageSize=100$queryUser');
  }

  @override
  Future<List<ReservationItem>> fetchOwnerReservations() async {
    return _fetchReservations('/reservations/owner-reservations?pageSize=100');
  }

  Future<List<ReservationItem>> _fetchReservations(String path) async {
    final session = await _requireSession();

    final response = await http.get(
      Uri.parse(AppSetting.apiUrl(path)),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);

    final data = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return data.map(_mapReservation).toList();
  }

  @override
  Future<void> createVisitReservation({
    required int logementId,
    required DateTime visitDate,
    required String visitTime,
    String? message,
  }) async {
    final session = await _requireSession();
    final payload = {
      'logementId': logementId,
      'visitDate': _formatDateOnly(visitDate),
      'visitTime': visitTime,
      'message': message?.trim(),
    };

    final primary = await http.post(
      Uri.parse(AppSetting.apiUrl('/visit-requests')),
      headers: _headers(session.token),
      body: jsonEncode(payload),
    );

    var body = _decodeBody(primary);
    await _handleAuthFailure(primary);
    if (primary.statusCode >= 200 && primary.statusCode < 300) {
      return;
    }
    if (primary.statusCode != 404 && primary.statusCode != 405) {
      _ensureSuccess(primary, body);
      return;
    }

    final fallback = await http.post(
      Uri.parse(AppSetting.apiUrl('/reservations')),
      headers: _headers(session.token),
      body: jsonEncode({...payload, 'type': 'visit'}),
    );

    body = _decodeBody(fallback);
    await _handleAuthFailure(fallback);
    _ensureSuccess(fallback, body);
  }

  @override
  Future<VisitSlotsSuggestion> fetchAvailableVisitSlots({
    required int logementId,
    required DateTime visitDate,
    required String preference,
  }) async {
    final session = await _requireSession();
    final dateText = _formatDateOnly(visitDate);
    final encodedPreference = Uri.encodeQueryComponent(preference.trim());
    final uri = AppSetting.apiUrl(
      '/visit-requests/available-slots?logementId=$logementId&visitDate=$dateText&preference=$encodedPreference',
    );

    final response = await http.get(
      Uri.parse(uri),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final rawSlots = data['availableSlots'] as List<dynamic>? ?? const [];
    final slots = rawSlots.map((slot) => slot.toString()).toList();

    return VisitSlotsSuggestion(
      availableSlots: slots,
      recommendedSlot: data['recommendedSlot']?.toString(),
      recommendationReason:
          data['recommendationReason']?.toString() ??
          'Créneau recommandé car il est disponible et proche de ton choix.',
    );
  }

  @override
  Future<void> createBookingReservation({
    required int logementId,
    required String startDate,
    required String endDate,
    int? numberOfMonths,
    String? message,
  }) async {
    final session = await _requireSession();

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/reservations')),
      headers: _headers(session.token),
      body: jsonEncode({
        'logementId': logementId,
        'type': 'booking',
        'startDate': startDate,
        'endDate': endDate,
        'numberOfMonths': numberOfMonths,
        'message': message?.trim(),
      }),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  @override
  Future<PaymentCheckoutSession> createPaymentCheckoutSession(
    int reservationId,
  ) async {
    final session = await _requireSession();

    final response = await http.post(
      Uri.parse(
        AppSetting.apiUrl(
          '/payments/reservations/$reservationId/checkout-session',
        ),
      ),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
    return _mapPayment(body['data'] as Map<String, dynamic>? ?? const {});
  }

  @override
  Future<PaymentCheckoutSession> syncPayment(
    int reservationId, {
    String? sessionId,
  }) async {
    final session = await _requireSession();

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/payments/reservations/$reservationId/sync')),
      headers: _headers(session.token),
      body: jsonEncode({'sessionId': sessionId}),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
    return _mapPayment(body['data'] as Map<String, dynamic>? ?? const {});
  }

  @override
  Future<PaymentCheckoutSession> fetchPaymentStatus(int reservationId) async {
    final session = await _requireSession();

    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/payments/reservations/$reservationId/status')),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
    return _mapPayment(body['data'] as Map<String, dynamic>? ?? const {});
  }

  @override
  Future<void> cancelReservation(int reservationId) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reservations/$reservationId/cancel')),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  @override
  Future<void> acceptReservation(
    int reservationId, {
    String? ownerResponseMessage,
  }) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reservations/$reservationId/accept')),
      headers: _headers(session.token),
      body: jsonEncode({'ownerResponseMessage': ownerResponseMessage?.trim()}),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  @override
  Future<void> rejectReservation(
    int reservationId, {
    String? ownerResponseMessage,
  }) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reservations/$reservationId/refuse')),
      headers: _headers(session.token),
      body: jsonEncode({'ownerResponseMessage': ownerResponseMessage?.trim()}),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  @override
  Future<void> completeReservation(int reservationId) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reservations/$reservationId/complete')),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  @override
  Future<void> ownerCancelReservation(
    int reservationId, {
    String? reason,
  }) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reservations/$reservationId/owner-cancel')),
      headers: _headers(session.token),
      body: jsonEncode({'ownerResponseMessage': reason?.trim()}),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  Future<AuthSession> _requireSession() async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    return session;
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
      requestedRoute: '/reservations',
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

  Future<void> _handleAuthFailure(http.Response response) async {
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/reservations',
    );
  }

  ReservationItem _mapReservation(Map<String, dynamic> item) {
    final logement = item['logement'] as Map<String, dynamic>? ?? const {};
    final student = item['student'] as Map<String, dynamic>? ?? const {};
    final studentUser = student['user'] as Map<String, dynamic>? ?? const {};
    final owner = logement['owner'] as Map<String, dynamic>? ?? const {};
    final ownerUser = owner['user'] as Map<String, dynamic>? ?? const {};

    return ReservationItem(
      id: _parseInt(item['id']),
      type: item['type']?.toString() ?? 'visit',
      status: item['status']?.toString() ?? 'pending',
      propertyId: _parseNullableInt(logement['id']),
      propertyTitle: logement['title']?.toString() ?? 'Logement',
      location: logement['city']?.toString().trim().isNotEmpty == true
          ? logement['city'].toString()
          : logement['location']?.toString() ?? 'Localisation indisponible',
      requestedDate: _parseDate(item['requestedDate']),
      studentName: _studentDisplayName(student, studentUser),
      studentEmail: studentUser['email']?.toString(),
      ownerName:
          owner['agencyName']?.toString() ?? ownerUser['username']?.toString(),
      visitDate: _parseDate(item['visitDate']),
      startDate: item['startDate']?.toString(),
      endDate: item['endDate']?.toString(),
      numberOfMonths: _parseNullableInt(item['numberOfMonths']),
      message: item['message']?.toString(),
      ownerResponseMessage: item['ownerResponseMessage']?.toString(),
      paymentStatus: item['paymentStatus']?.toString() ?? 'unpaid',
      paymentProvider: item['paymentProvider']?.toString(),
      paymentCurrency: item['paymentCurrency']?.toString(),
      paymentAmount: _parseNullableDouble(item['paymentAmount']),
      paidAt: _parseDate(item['paidAt']),
    );
  }

  PaymentCheckoutSession _mapPayment(Map<String, dynamic> item) {
    return PaymentCheckoutSession(
      reservationId: _parseInt(item['reservationId']),
      status: item['status']?.toString() ?? 'unpaid',
      provider: item['provider']?.toString(),
      amount: _parseNullableDouble(item['amount']),
      currency: item['currency']?.toString(),
      paidAt: _parseDate(item['paidAt']),
      sessionId: item['sessionId']?.toString(),
      checkoutUrl: item['checkoutUrl']?.toString(),
    );
  }

  String? _studentDisplayName(
    Map<String, dynamic> student,
    Map<String, dynamic> user,
  ) {
    final fullName = [
      student['prenom']?.toString().trim(),
      student['nom']?.toString().trim(),
    ].whereType<String>().where((part) => part.isNotEmpty).join(' ');

    if (fullName.isNotEmpty) {
      return fullName;
    }

    return user['username']?.toString() ?? user['email']?.toString();
  }

  int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  int? _parseNullableInt(dynamic value) {
    final parsed = int.tryParse(value?.toString() ?? '');
    return parsed;
  }

  double? _parseNullableDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '');
  }

  DateTime? _parseDate(dynamic value) {
    final text = value?.toString();
    if (text == null || text.isEmpty) {
      return null;
    }
    return DateTime.tryParse(text);
  }

  @override
  Future<void> proposeVisitTime(
    int reservationId, {
    required DateTime visitDate,
    required String visitTime,
    String? ownerResponseMessage,
  }) async {
    final session = await _requireSession();

    final response = await http.post(
      Uri.parse(
        AppSetting.apiUrl('/visit-requests/$reservationId/propose-time'),
      ),
      headers: _headers(session.token),
      body: jsonEncode({
        'visitDate': _formatDateOnly(visitDate),
        'visitTime': visitTime,
        'ownerResponseMessage': ownerResponseMessage?.trim(),
      }),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  String _formatDateOnly(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
