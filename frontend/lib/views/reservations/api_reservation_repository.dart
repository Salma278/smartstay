import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';
import 'package:smartstay/model/auth%202/domain/entities/auth_session.dart';

import 'reservation_item.dart';

class ApiReservationRepository {
  ApiReservationRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<List<ReservationItem>> fetchMyReservations() async {
    return _fetchReservations('/reservations/my-reservations?pageSize=100');
  }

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

  Future<void> createVisitReservation({
    required int logementId,
    required DateTime visitDate,
    String? message,
  }) async {
    final session = await _requireSession();

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/reservations')),
      headers: _headers(session.token),
      body: jsonEncode({
        'logementId': logementId,
        'type': 'visit',
        'visitDate': visitDate.toIso8601String(),
        'message': message?.trim(),
      }),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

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

  Future<void> acceptReservation(
    int reservationId, {
    String? ownerResponseMessage,
  }) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reservations/$reservationId/accept')),
      headers: _headers(session.token),
      body: jsonEncode({
        'ownerResponseMessage': ownerResponseMessage?.trim(),
      }),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  Future<void> rejectReservation(
    int reservationId, {
    String? ownerResponseMessage,
  }) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reservations/$reservationId/refuse')),
      headers: _headers(session.token),
      body: jsonEncode({
        'ownerResponseMessage': ownerResponseMessage?.trim(),
      }),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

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

  Future<void> ownerCancelReservation(
    int reservationId, {
    String? reason,
  }) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reservations/$reservationId/owner-cancel')),
      headers: _headers(session.token),
      body: jsonEncode({
        'ownerResponseMessage': reason?.trim(),
      }),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  Future<AuthSession> _requireSession() async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session introuvable');
    }
    return session;
  }

  Map<String, String> _headers(String token) => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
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
    if (response.statusCode == 401 || response.statusCode == 403) {
      await _authRepository.clearSession();
      throw Exception('Session expirée, reconnecte-toi');
    }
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
      location:
          logement['city']?.toString().trim().isNotEmpty == true
              ? logement['city'].toString()
              : logement['location']?.toString() ?? 'Localisation indisponible',
      requestedDate: _parseDate(item['requestedDate']),
      studentName: _studentDisplayName(student, studentUser),
      studentEmail: studentUser['email']?.toString(),
      ownerName: owner['agencyName']?.toString() ?? ownerUser['username']?.toString(),
      visitDate: _parseDate(item['visitDate']),
      startDate: item['startDate']?.toString(),
      endDate: item['endDate']?.toString(),
      numberOfMonths: _parseNullableInt(item['numberOfMonths']),
      message: item['message']?.toString(),
      ownerResponseMessage: item['ownerResponseMessage']?.toString(),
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

  DateTime? _parseDate(dynamic value) {
    final text = value?.toString();
    if (text == null || text.isEmpty) {
      return null;
    }
    return DateTime.tryParse(text);
  }
}
