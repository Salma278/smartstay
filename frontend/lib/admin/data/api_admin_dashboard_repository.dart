import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/admin/domain/enteties/admin_dashboard_data.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';
import 'package:smartstay/views/home/property.dart';

class ApiAdminDashboardRepository {
  ApiAdminDashboardRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;
  static const Set<int> _fallbackRetryStatus = {404, 405};

  Future<http.Response> _getWithFallback({
    required String token,
    required List<String> paths,
    Map<String, String>? queryParameters,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final uri = Uri.parse(
        AppSetting.apiUrl(path),
      ).replace(queryParameters: queryParameters);
      final response = await http.get(uri, headers: _headers(token: token));
      lastResponse = response;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (!_fallbackRetryStatus.contains(response.statusCode)) {
        return response;
      }
    }
    return lastResponse!;
  }

  Future<http.Response> _postWithFallback({
    required String token,
    required List<String> paths,
    required Map<String, dynamic> body,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final response = await http.post(
        Uri.parse(AppSetting.apiUrl(path)),
        headers: _headers(token: token),
        body: jsonEncode(body),
      );
      lastResponse = response;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (!_fallbackRetryStatus.contains(response.statusCode)) {
        return response;
      }
    }
    return lastResponse!;
  }

  Future<http.Response> _putWithFallback({
    required String token,
    required List<String> paths,
    required Map<String, dynamic> body,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final response = await http.put(
        Uri.parse(AppSetting.apiUrl(path)),
        headers: _headers(token: token),
        body: jsonEncode(body),
      );
      lastResponse = response;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (!_fallbackRetryStatus.contains(response.statusCode)) {
        return response;
      }
    }
    return lastResponse!;
  }

  Future<http.Response> _deleteWithFallback({
    required String token,
    required List<String> paths,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final response = await http.delete(
        Uri.parse(AppSetting.apiUrl(path)),
        headers: _headers(token: token),
      );
      lastResponse = response;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (!_fallbackRetryStatus.contains(response.statusCode)) {
        return response;
      }
    }
    return lastResponse!;
  }

  Future<String> _getAdminToken() async {
    final savedSession = await _authRepository.getSavedSession();
    if (savedSession != null && savedSession.token.trim().isNotEmpty) {
      return savedSession.token;
    }

    final restoredSession = await _authRepository.restoreSession();
    if (restoredSession != null && restoredSession.token.trim().isNotEmpty) {
      return restoredSession.token;
    }

    throw Exception('Session administrateur introuvable');
  }

  Future<AdminDashboardData> fetchDashboardData() async {
    final token = await _getAdminToken();

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/dashboard'],
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final recentUsers = _asMapList(data['recentUsers']);
    final recentReservations = _asMapList(data['recentReservations']);
    final recentLogements = _asMapList(data['recentLogements']);
    final pendingOwnerPublications = _asMapList(
      data['pendingOwnerPublications'],
    );
    final pendingColocationRequests = _asMapList(
      data['pendingColocationRequests'],
    );

    final averagePrice = recentLogements.isEmpty
        ? 0.0
        : recentLogements.fold<double>(
              0,
              (sum, item) => sum + _toDouble(item['price']),
            ) /
            recentLogements.length;

    final usesCompactDashboard =
        data.containsKey('usersCount') || data.containsKey('listingsCount');
    final fallbackRecentLogements = usesCompactDashboard
        ? await _fetchLatestProperties(token)
        : recentLogements;

    return AdminDashboardData(
      totalProperties: usesCompactDashboard
          ? _parseInt(data['listingsCount'])
          : _parseInt(data['logementCount']),
      totalFavorites: usesCompactDashboard
          ? 0
          : _parseInt(data['favoriteCount']),
      totalApproved: usesCompactDashboard
          ? _parseInt(data['activeListingsCount'])
          : _parseInt(data['approvedLogementCount']).clamp(
        0,
        _parseInt(data['logementCount']),
      ),
      totalRejected: usesCompactDashboard
          ? _parseInt(data['suspiciousListingsCount'])
          : _parseInt(data['rejectedLogementCount']),
      ownerOffers: usesCompactDashboard
          ? 0
          : _parseInt(data['ownerCount']),
      pendingItems: usesCompactDashboard
          ? _parseInt(data['suspiciousListingsCount'])
          : (
          _parseInt(data['pendingReportCount']) +
          pendingColocationRequests.length +
          pendingOwnerPublications.length),
      totalStudents: usesCompactDashboard
          ? _parseInt(data['usersCount'])
          : _parseInt(data['studentCount']),
      averagePrice: usesCompactDashboard ? 0.0 : averagePrice,
      recentActivities: _buildActivities(
        recentUsers: recentUsers,
        recentReservations: recentReservations,
        recentLogements: fallbackRecentLogements,
      ),
      approvalNotifications: _buildApprovalNotifications(
        pendingColocationRequests,
      ),
      latestProperties: fallbackRecentLogements
          .map(_mapLogementToProperty)
          .toList(),
      userManagementItems: recentUsers.map(_mapUserManagementItem).toList(),
      ownerManagementItems: pendingOwnerPublications
          .where((item) => item['owner'] != null)
          .map(_mapOwnerManagementItem)
          .toList(),
    );
  }

  Future<void> createStudent({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
  }) async {
    await _postAuthorized(
      path: '/etudiants',
      body: {
        'nom': nom.trim(),
        'prenom': prenom.trim(),
        'email': email.trim(),
        'password': password,
        'phone': phone.trim(),
      },
    );
  }

  Future<void> createOwner({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
    String? agencyName,
    String? address,
  }) async {
    final fullName = [prenom.trim(), nom.trim()]
        .where((value) => value.isNotEmpty)
        .join(' ')
        .trim();

    await _postAuthorized(
      path: '/owners',
      body: {
        'email': email.trim(),
        'password': password,
        'phone': phone.trim(),
        'address': address?.trim(),
        'agencyName': (agencyName?.trim().isNotEmpty ?? false)
            ? agencyName!.trim()
            : (fullName.isEmpty ? nom.trim() : fullName),
      },
    );
  }

  Future<void> _postAuthorized({
    required String path,
    required Map<String, dynamic> body,
  }) async {
    final token = await _getAdminToken();

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl(path)),
      headers: _headers(token: token),
      body: jsonEncode(body),
    );

    final decodedBody = _decodeBody(response);
    _ensureSuccess(response, decodedBody);
  }

  List<AdminActivityData> _buildActivities({
    required List<Map<String, dynamic>> recentUsers,
    required List<Map<String, dynamic>> recentReservations,
    required List<Map<String, dynamic>> recentLogements,
  }) {
    final activities = <AdminActivityData>[
      ...recentUsers.map(
        (user) => AdminActivityData(
          type: 'user',
          title: 'Nouvel utilisateur: ${_displayUserName(user)}',
          subtitle: '${_roleLabel(user['user_role'])} - ${user['email'] ?? ''}',
        ),
      ),
      ...recentReservations.map(
        (reservation) => AdminActivityData(
          type: 'reservation',
          title: 'Nouvelle reservation',
          subtitle:
              '${_nestedUserName(reservation['student'])} - ${_nestedValue(reservation['logement'], 'title', fallback: 'Logement')}',
        ),
      ),
      ...recentLogements.map(
        (logement) => AdminActivityData(
          type: 'property',
          title: logement['title']?.toString() ?? 'Nouveau logement',
          subtitle:
              '${logement['city']?.toString() ?? 'Ville inconnue'} - ${_mapPropertyType(logement['details']?.toString())}',
        ),
      ),
    ];

    if (activities.isEmpty) {
      return const [
        AdminActivityData(
          type: 'empty',
          title: 'Aucune activite recente',
          subtitle: 'Les nouvelles actions admin apparaitront ici',
        ),
      ];
    }

    return activities.take(6).toList();
  }

  List<AdminApprovalData> _buildApprovalNotifications(
    List<Map<String, dynamic>> pendingColocationRequests,
  ) {
    if (pendingColocationRequests.isEmpty) {
      return const [
        AdminApprovalData(
          title: 'Aucune demande en attente',
          subtitle: 'Les validations admin apparaitront ici',
          status: 'approved',
        ),
      ];
    }

    return pendingColocationRequests.map((request) {
      final requester = _nestedUserName(request['requester']);
      final receiver = _nestedUserName(request['receiver']);
      final logementTitle = _nestedValue(
        request['logement'],
        'title',
        fallback: 'logement',
      );

      return AdminApprovalData(
        title: '$requester -> $receiver',
        subtitle: 'Demande de colocation pour $logementTitle',
        status: 'pending',
      );
    }).toList();
  }

  AdminUserManagementData _mapUserManagementItem(Map<String, dynamic> user) {
    return AdminUserManagementData(
      userId: _parseInt(user['id']),
      name: _displayUserName(user),
      email: user['email']?.toString() ?? 'Email indisponible',
      role: _roleLabel(user['user_role']),
      status: user['blocked'] == true ? 'Bloque' : 'Actif',
    );
  }

  AdminOwnerManagementData _mapOwnerManagementItem(
    Map<String, dynamic> publication,
  ) {
    final owner = publication['owner'] as Map<String, dynamic>? ?? const {};
    final ownerUser = owner['user'] as Map<String, dynamic>? ?? const {};
    final fallbackOwnerName = owner['agencyName']?.toString().trim() ?? '';

    return AdminOwnerManagementData(
      logementId: _parseInt(publication['id']),
      ownerName: fallbackOwnerName.isNotEmpty
          ? fallbackOwnerName
          : _nestedUserName(ownerUser),
      propertyTitle: publication['title']?.toString() ?? 'Annonce',
      city: publication['city']?.toString() ?? 'Ville inconnue',
      status: _moderationLabel(
        publication['status']?.toString() ??
            publication['moderationStatus']?.toString(),
      ),
      amount: '${_parseInt(publication['price'])} TND',
      property: _mapLogementToProperty(publication),
    );
  }

  Future<void> approveLogement(int logementId) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: [
        '/admin/properties/$logementId/validate',
        '/admin/logements/$logementId/validate',
      ],
      body: const {'approved': true},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> rejectLogement(int logementId, {String? reason}) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: [
        '/admin/properties/$logementId/validate',
        '/admin/logements/$logementId/reject',
      ],
      body: {
        'approved': false,
        'reason': (reason?.trim().isNotEmpty ?? false)
            ? reason!.trim()
            : "Annonce refusée par l'administration",
      },
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  // Users Management
  Future<Map<String, dynamic>> getUsers({
    String? role,
    bool? blocked,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (role != null) params['user_role'] = role;
    if (blocked != null) params['blocked'] = blocked.toString();
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/users'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<Map<String, dynamic>> getAuditLogs({
    int page = 0,
    int pageSize = 25,
    String? action,
    String? status,
    String? targetType,
  }) async {
    final token = await _getAdminToken();
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (action != null && action.trim().isNotEmpty) params['action'] = action.trim();
    if (status != null && status.trim().isNotEmpty) params['status'] = status.trim();
    if (targetType != null && targetType.trim().isNotEmpty) params['targetType'] = targetType.trim();

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/audit-logs'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<Map<String, dynamic>> getUser(int userId) async {
    final token = await _getAdminToken();
    final response = await _getWithFallback(
      token: token,
      paths: ['/admin/users/$userId'],
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<void> updateUser(int userId, Map<String, dynamic> data) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/users/$userId'],
      body: {'data': data},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> deleteUser(int userId) async {
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: ['/admin/users/$userId'],
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> blockUser(int userId, bool blocked) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: [
        '/admin/users/$userId/status',
        '/admin/users/$userId/block',
      ],
      body: {
        'status': blocked ? 'suspended' : 'active',
        'blocked': blocked,
      },
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> verifyOwner(int userId, bool verified) async {
    final token = await _getAdminToken();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/admin/users/$userId/verify-owner')),
      headers: _headers(token: token),
      body: jsonEncode({'verified': verified}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  // Logements Management
  Future<Map<String, dynamic>> getLogements({
    String? city,
    String? moderationStatus,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (city != null && city.trim().isNotEmpty) params['city'] = city.trim();
    if (moderationStatus != null) params['moderationStatus'] = moderationStatus;
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/properties', '/admin/logements'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<Map<String, dynamic>> getLogement(int logementId) async {
    final token = await _getAdminToken();
    final response = await _getWithFallback(
      token: token,
      paths: ['/admin/properties/$logementId', '/admin/logements/$logementId'],
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<void> updateLogement(int logementId, Map<String, dynamic> data) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/properties/$logementId', '/admin/logements/$logementId'],
      body: {'data': data, ...data},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> deleteLogement(int logementId) async {
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: ['/admin/properties/$logementId', '/admin/logements/$logementId'],
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  // Reports Management
  Future<Map<String, dynamic>> getReports({
    String? status,
    String? type,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (status != null) params['status'] = status;
    if (type != null) params['type'] = type;
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/reports'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<void> resolveReport(int reportId) async {
    final token = await _getAdminToken();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/admin/reports/$reportId/resolve')),
      headers: _headers(token: token),
      body: jsonEncode({}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> closeReport(int reportId) async {
    final token = await _getAdminToken();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/admin/reports/$reportId/close')),
      headers: _headers(token: token),
      body: jsonEncode({}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  // Reviews Management
  Future<Map<String, dynamic>> getReviews({
    int? logementId,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (logementId != null) params['logement'] = logementId.toString();
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();

    final uri = Uri.parse(AppSetting.apiUrl('/admin/reviews')).replace(queryParameters: params);
    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/reviews'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<void> deleteReview(int reviewId) async {
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: ['/admin/reviews/$reviewId'],
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  // Colocations Management
  Future<Map<String, dynamic>> getColocationRequests({
    String? status,
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (status != null) params['status'] = status;

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/colocations/requests', '/admin/roommates'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<void> deleteColocationRequest(int requestId) async {
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: [
        '/admin/colocations/requests/$requestId',
        '/admin/roommates/$requestId',
      ],
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  // Conversations Management
  Future<Map<String, dynamic>> getConversations({
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/conversations'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  Future<void> deleteMessage(int messageId) async {
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: ['/admin/messages/$messageId'],
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Property _mapLogementToProperty(Map<String, dynamic> item) {
    final logementId = _parseInt(item['id']);
    final owner = item['owner'] as Map<String, dynamic>? ?? const {};
    final reviews = _asMapList(item['reviews']);
    final images = _asMapList(item['images']);

    return Property(
      id: logementId.toString(),
      logementId: logementId,
      nom: item['title']?.toString() ?? 'Logement',
      type: _mapPropertyType(item['details']?.toString()),
      lieu:
          item['city']?.toString().trim().isNotEmpty == true
              ? item['city'].toString()
              : item['location']?.toString() ?? 'Localisation indisponible',
      prix: _parseInt(item['price']),
      note: _averageRating(reviews),
      imageUrl: _imageUrl(images),
      imageUrls: images
          .map((image) => image['url']?.toString() ?? '')
          .where((url) => url.trim().isNotEmpty)
          .map((url) {
            if (url.startsWith('http://') || url.startsWith('https://')) {
              return url;
            }
            return '${AppSetting.baseUrl}${url.startsWith('/') ? '' : '/'}$url';
          })
          .toList(),
      description: item['description']?.toString() ?? 'Aucune description',
      distance: item['availableNow'] == true
          ? 'Disponible maintenant'
          : 'Disponibilite a confirmer',
      facilities: _facilities(item),
      ownerId: _parseInt(owner['id']),
      address: item['address']?.toString(),
      availableNow: item['availableNow'] == true,
      rules: _rules(item),
    );
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    return (value as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  Map<String, String> _headers({required String token}) => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
  };

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) {
      return const {};
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      // Some backends may return plain text like "Method Not Allowed"
    }
    return {'message': response.body.trim()};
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

  String _displayUserName(Map<String, dynamic> user) {
    final username = user['username']?.toString().trim() ?? '';
    if (username.isNotEmpty) {
      return username;
    }

    final firstName = user['firstName']?.toString().trim() ?? '';
    final lastName = user['lastName']?.toString().trim() ?? '';
    final fullName = '$firstName $lastName'.trim();
    if (fullName.isNotEmpty) {
      return fullName;
    }

    return user['email']?.toString() ?? 'Utilisateur';
  }

  String _nestedUserName(dynamic value) {
    final map = value as Map<String, dynamic>? ?? const {};
    final directName = _displayUserName(map);
    if (directName != 'Utilisateur') {
      return directName;
    }

    final nestedUser = map['user'] as Map<String, dynamic>? ?? const {};
    return _displayUserName(nestedUser);
  }

  String _nestedValue(
    dynamic value,
    String key, {
    required String fallback,
  }) {
    final map = value as Map<String, dynamic>? ?? const {};
    final resolved = map[key]?.toString().trim() ?? '';
    return resolved.isEmpty ? fallback : resolved;
  }

  String _roleLabel(dynamic value) {
    switch ((value ?? '').toString().toLowerCase()) {
      case 'admin':
        return 'Admin';
      case 'owner':
        return 'Proprietaire';
      case 'student':
        return 'Etudiant';
      default:
        return 'Utilisateur';
    }
  }

  String _moderationLabel(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'approved':
        return 'Approuve';
      case 'rejected':
        return 'Rejete';
      case 'pending':
        return 'En attente';
      default:
        return 'Publie';
    }
  }

  String _mapPropertyType(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'studio':
        return 'Studio';
      case 'colocation':
        return 'Colocation';
      case 'appartement':
        return 'Appartement';
      default:
        return 'Logement';
    }
  }

  String _imageUrl(List<Map<String, dynamic>> images) {
    if (images.isEmpty) {
      return '';
    }

    final url = images.first['url']?.toString() ?? '';
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    if (url.isEmpty) {
      return '';
    }

    return '${AppSetting.baseUrl}${url.startsWith('/') ? '' : '/'}$url';
  }

  double _averageRating(List<Map<String, dynamic>> reviews) {
    if (reviews.isEmpty) {
      return 0;
    }

    final total = reviews.fold<double>(
      0,
      (sum, item) => sum + _toDouble(item['rating']),
    );
    return total / reviews.length;
  }

  List<String> _facilities(Map<String, dynamic> item) {
    final facilities = <String>[];

    if (item['rooms'] != null) {
      facilities.add('${_parseInt(item['rooms'])} chambres');
    }
    if (item['smokingAllowed'] == true) {
      facilities.add('Fumeur accepte');
    }
    if (item['petsAllowed'] == true) {
      facilities.add('Animaux acceptes');
    }
    final cleanliness = item['cleanlinessLevel']?.toString();
    if (cleanliness != null && cleanliness.isNotEmpty) {
      facilities.add('Proprete $cleanliness');
    }
    final gender = item['preferredGender']?.toString();
    if (gender != null && gender.isNotEmpty && gender != 'any') {
      facilities.add(gender == 'male' ? 'Garcons' : 'Filles');
    }

    return facilities;
  }

  List<String> _rules(Map<String, dynamic> item) {
    final rules = <String>[];

    if (item['smokingAllowed'] == false) {
      rules.add('Non fumeur');
    }
    if (item['petsAllowed'] == false) {
      rules.add('Pas d\'animaux');
    }
    final duration = item['durationPreference']?.toString();
    if (duration != null && duration.isNotEmpty) {
      rules.add('Duree souhaitee: $duration');
    }

    return rules;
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

  double _toDouble(dynamic value) {
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<List<Map<String, dynamic>>> _fetchLatestProperties(String token) async {
    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/properties', '/admin/logements'],
      queryParameters: const {'page': '0', 'pageSize': '5', '_start': '0', '_limit': '5'},
    );
    final body = _decodeBody(response);
    if (response.statusCode < 200 || response.statusCode >= 300) return const [];
    return _asMapList(body['data']);
  }
}
