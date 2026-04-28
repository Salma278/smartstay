import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';
import 'package:smartstay/model/profile/domain/repositories/account_repository.dart';

class ApiAccountRepository implements AccountRepository {
  ApiAccountRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  @override
  Future<AccountProfile> fetchMyProfile() async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    final endpoint = session.isOwner ? '/owner/me' : '/etudiant/me';
    final response = await http.get(
      Uri.parse(AppSetting.apiUrl(endpoint)),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    return _parseAccountProfile(data, fallbackRole: session.userRole);
  }

  @override
  Future<AccountProfile> updateMyProfile({
    required String displayName,
    required String email,
    String? username,
    String? phone,
    String? address,
    String? bio,
    String? university,
    String? preferredLocation,
    String? roommatePreference,
    num? budget,
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    final trimmedDisplayName = displayName.trim();
    if (trimmedDisplayName.isEmpty) {
      throw Exception('Le nom est obligatoire');
    }

    final trimmedEmail = email.trim();
    final trimmedUsername = username?.trim();
    final shouldUpdateAuthProfile =
        trimmedEmail != session.email ||
        ((trimmedUsername?.isNotEmpty ?? false) &&
            trimmedUsername != session.username);

    if (shouldUpdateAuthProfile) {
      final authResponse = await http.put(
        Uri.parse(AppSetting.apiUrl('/auth/profile')),
        headers: _headers(session.token),
        body: jsonEncode({'email': trimmedEmail, 'username': trimmedUsername}),
      );

      final authBody = _decodeBody(authResponse);
      await _handleAuthFailure(authResponse);
      _ensureSuccess(authResponse, authBody);
    }

    final rolePath = session.isOwner ? '/owner/me' : '/etudiant/me';
    final rolePayload = session.isOwner
        ? {
            'agencyName': trimmedDisplayName,
            'phone': phone?.trim(),
            'address': address?.trim(),
            'description': bio?.trim(),
          }
        : {
            ..._splitStudentName(trimmedDisplayName),
            'phone': phone?.trim(),
            'address': address?.trim(),
            'bio': bio?.trim(),
            'university': university?.trim(),
            'budget': budget,
            'preferredLocation': preferredLocation?.trim(),
            'roommatePreference': roommatePreference?.trim(),
          };

    final roleResponse = await http.put(
      Uri.parse(AppSetting.apiUrl(rolePath)),
      headers: _headers(session.token),
      body: jsonEncode(rolePayload),
    );

    final roleBody = _decodeBody(roleResponse);
    await _handleAuthFailure(roleResponse);
    _ensureSuccess(roleResponse, roleBody);

    await _authRepository.saveSession(
      session.copyWith(
        email: trimmedEmail,
        username: trimmedUsername?.isEmpty ?? true
            ? session.username
            : trimmedUsername,
      ),
    );

    final data = roleBody['data'] as Map<String, dynamic>? ?? const {};
    return _parseAccountProfile(data, fallbackRole: session.userRole);
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/auth/change-password')),
      headers: _headers(session.token),
      body: jsonEncode({
        'oldPassword': currentPassword,
        'newPassword': newPassword,
      }),
    );

    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);
  }

  @override
  Future<AccountProfile> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileName,
    String? mimeType,
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/profile/me/avatar-base64')),
      headers: _headers(session.token),
      body: jsonEncode({
        'fileName': fileName,
        'mimeType': mimeType ?? 'image/png',
        'imageBase64': base64Encode(bytes),
      }),
    );
    final body = _decodeBody(response);
    await _handleAuthFailure(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final profileData =
        data['privateProfile'] as Map<String, dynamic>? ??
        data['publicProfile'] as Map<String, dynamic>? ??
        data;
    final profile = _parseProfileApiAccountProfile(
      profileData,
      fallbackRole: session.userRole,
    );
    final refreshedAvatarUrl = profile.avatarUrl;

    if (refreshedAvatarUrl == null || refreshedAvatarUrl.isEmpty) {
      return profile;
    }

    return AccountProfile(
      id: profile.id,
      email: profile.email,
      role: profile.role,
      displayName: profile.displayName,
      username: profile.username,
      phone: profile.phone,
      address: profile.address,
      bio: profile.bio,
      university: profile.university,
      faculty: profile.faculty,
      budget: profile.budget,
      preferredLocation: profile.preferredLocation,
      roommatePreference: profile.roommatePreference,
      agencyName: profile.agencyName,
      avatarUrl:
          '$refreshedAvatarUrl?v=${DateTime.now().millisecondsSinceEpoch}',
      verified: profile.verified,
    );
  }

  AccountProfile _parseProfileApiAccountProfile(
    Map<String, dynamic> data, {
    required String fallbackRole,
  }) {
    final role = data['type']?.toString() ?? fallbackRole;
    final isOwner = role.toLowerCase() == 'owner';
    final user = data['user'] as Map<String, dynamic>? ?? const {};
    final displayName =
        data['fullName']?.toString().trim() ??
        data['agencyName']?.toString().trim() ??
        '';

    return AccountProfile(
      id: _parseInt(data['id']),
      email: data['email']?.toString() ?? '',
      role: role,
      displayName: displayName.isEmpty
          ? (user['username']?.toString() ?? '')
          : displayName,
      username: user['username']?.toString(),
      phone: data['phone']?.toString(),
      address: data['address']?.toString() ?? data['city']?.toString(),
      bio: data['bio']?.toString(),
      university: data['university']?.toString(),
      faculty: data['faculty']?.toString(),
      budget: _parseNum(data['budget']),
      preferredLocation: null,
      roommatePreference: null,
      agencyName: data['agencyName']?.toString(),
      avatarUrl: _absoluteUrl(data['avatar']?.toString()),
      verified: data['verified'] == true || !isOwner,
    );
  }

  Map<String, dynamic> _splitStudentName(String value) {
    final parts = value
        .split(RegExp(r'\s+'))
        .where((part) => part.trim().isNotEmpty)
        .toList();

    return {
      'prenom': parts.isNotEmpty ? parts.first : value,
      'nom': parts.length > 1 ? parts.sublist(1).join(' ') : '',
    };
  }

  AccountProfile _parseAccountProfile(
    Map<String, dynamic> data, {
    required String fallbackRole,
  }) {
    final user = data['user'] as Map<String, dynamic>? ?? const {};
    final photo = data['photo'] as Map<String, dynamic>? ?? const {};
    final mainImage = data['main_image'] as Map<String, dynamic>? ?? const {};
    final role = user['user_role']?.toString() ?? fallbackRole;
    final isOwner = role.toLowerCase() == 'owner';
    final studentDisplayName = [
      data['prenom']?.toString().trim(),
      data['nom']?.toString().trim(),
    ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
    final ownerDisplayName = data['agencyName']?.toString().trim();
    final displayName = isOwner
        ? ((ownerDisplayName?.isNotEmpty ?? false)
              ? ownerDisplayName!
              : (user['username']?.toString() ?? 'Owner'))
        : studentDisplayName;

    final avatarUrl = _absoluteUrl(
      isOwner ? mainImage['url']?.toString() : photo['url']?.toString(),
    );

    return AccountProfile(
      id: _parseInt(data['id']),
      email: user['email']?.toString() ?? '',
      role: role,
      displayName: displayName.isEmpty
          ? (user['username']?.toString() ?? '')
          : displayName,
      username: user['username']?.toString(),
      phone: data['phone']?.toString(),
      address: data['address']?.toString(),
      bio: isOwner ? data['description']?.toString() : data['bio']?.toString(),
      university: data['university']?.toString(),
      faculty: data['faculty']?.toString(),
      budget: _parseNum(data['budget']),
      preferredLocation: data['preferredLocation']?.toString(),
      roommatePreference:
          data['roommatePreference']?.toString() ??
          data['preferences']?.toString(),
      agencyName: data['agencyName']?.toString(),
      avatarUrl: avatarUrl,
      verified: data['verified'] == true || !isOwner,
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
      requestedRoute: '/profile',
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
      requestedRoute: '/profile',
    );
  }

  int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  num? _parseNum(dynamic value) {
    if (value is num) {
      return value;
    }
    return num.tryParse(value?.toString() ?? '');
  }

  String? _absoluteUrl(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }

    return '${AppSetting.baseUrl}${value.startsWith('/') ? '' : '/'}$value';
  }
}
