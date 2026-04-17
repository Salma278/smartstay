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

    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/admin/dashboard')),
      headers: _headers(token: token),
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

    return AdminDashboardData(
      totalProperties: _parseInt(data['logementCount']),
      totalFavorites: _parseInt(data['favoriteCount']),
      totalApproved: _parseInt(data['approvedLogementCount']).clamp(
        0,
        _parseInt(data['logementCount']),
      ),
      totalRejected: _parseInt(data['rejectedLogementCount']),
      ownerOffers: _parseInt(data['ownerCount']),
      pendingItems:
          _parseInt(data['pendingReportCount']) +
          pendingColocationRequests.length +
          pendingOwnerPublications.length,
      totalStudents: _parseInt(data['studentCount']),
      averagePrice: averagePrice,
      recentActivities: _buildActivities(
        recentUsers: recentUsers,
        recentReservations: recentReservations,
        recentLogements: recentLogements,
      ),
      approvalNotifications: _buildApprovalNotifications(
        pendingColocationRequests,
      ),
      latestProperties: recentLogements.map(_mapLogementToProperty).toList(),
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
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/admin/logements/$logementId/validate')),
      headers: _headers(token: token),
      body: jsonEncode(const {}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> rejectLogement(int logementId, {String? reason}) async {
    final token = await _getAdminToken();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/admin/logements/$logementId/reject')),
      headers: _headers(token: token),
      body: jsonEncode({
        'reason': (reason?.trim().isNotEmpty ?? false)
            ? reason!.trim()
            : "Annonce refusée par l'administration",
      }),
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
}
