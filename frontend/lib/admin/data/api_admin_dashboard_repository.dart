/*
 * Repository API admin: centralise les appels backend du dashboard et des actions de moderation.
 */
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/admin/data/mappers/admin_student_publication_mapper.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/entities/admin_student_publication.dart';
import 'package:smartstay/admin/domain/repositories/admin_management_repository.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';

// Classe metier/utilitaire du module admin.
class ApiAdminDashboardRepository implements AdminManagementRepository {
  ApiAdminDashboardRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;
  // Codes qui autorisent d'essayer un endpoint alternatif.
  static const Set<int> _fallbackRetryStatus = {404, 405};

  // Cache court du dashboard pour limiter les appels répétitifs.
  static AdminDashboardData? _cachedDashboard;
  static DateTime? _cachedDashboardAt;
  static String? _cachedDashboardKey;
  static const Duration _dashboardCacheTtl = Duration(seconds: 45);
  void _invalidateDashboardCache() {
    _cachedDashboard = null;
    _cachedDashboardAt = null;
    _cachedDashboardKey = null;
  }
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
      // Succès direct.
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      // Erreur non "fallback": on s'arrête ici.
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
    Map<String, String>? queryParameters,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final uri = Uri.parse(
        AppSetting.apiUrl(path),
      ).replace(queryParameters: queryParameters);
      final response = await http.delete(uri, headers: _headers(token: token));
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

  @override
  Future<AdminDashboardData> fetchDashboardData({
    String period = '7d',
    String? from,
    String? to,
  }) async {
    final normalizedPeriod = period.trim().isEmpty ? '7d' : period.trim();
    final refreshNonce = DateTime.now().millisecondsSinceEpoch.toString();
    final cacheKey = '$normalizedPeriod|${from ?? ''}|${to ?? ''}|$refreshNonce';
    final now = DateTime.now();
    if (_cachedDashboard != null &&
        _cachedDashboardKey == cacheKey &&
        _cachedDashboardAt != null &&
        now.difference(_cachedDashboardAt!) <= _dashboardCacheTtl) {
      return _cachedDashboard!;
    }

    final token = await _getAdminToken();
    final accessProfile = await _fetchAccessProfileSafe();
    final queryParameters = <String, String>{
      'period': normalizedPeriod,
      if (from != null && from.trim().isNotEmpty) 'from': from.trim(),
      if (to != null && to.trim().isNotEmpty) 'to': to.trim(),
      '_refresh': refreshNonce,
    };

    final dashboardResponse = await _getWithFallback(
      token: token,
      paths: const ['/admin/dashboard'],
      queryParameters: queryParameters,
    );
    final dashboardBody = _decodeBody(dashboardResponse);
    _ensureSuccess(dashboardResponse, dashboardBody);
    final data = dashboardBody['data'] as Map<String, dynamic>? ?? const {};
    final summaryData = data['summary'] as Map<String, dynamic>? ?? const {};
    final chartData = data['chart'] as Map<String, dynamic>? ?? const {};
    final evolutionSummary =
        data['evolution'] as Map<String, dynamic>? ?? const {};
    final zonesData = data['zones'] as Map<String, dynamic>? ?? const {};
    final sections =
        data['dashboardSections'] as Map<String, dynamic>? ?? const {};
    final statsData = data['stats'] is Map<String, dynamic>
        ? data['stats'] as Map<String, dynamic>
        : (sections['stats'] is Map<String, dynamic>
              ? sections['stats'] as Map<String, dynamic>
              : const <String, dynamic>{});
    final evolutionRows = _asMapList(
      data['evolutionSeries'] ?? data['evolution'],
    );
    final evolutionData = sections['evolution'] is Map<String, dynamic>
        ? sections['evolution'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rejectionAnalysisData = _asMapList(
      data['rejectionAnalysis'] ?? sections['rejectionAnalysis'],
    );
    final activityData = _asMapList(data['recentActivity']);
    final insightsData = _asMapList(data['insights'] ?? data['smartInsights']);

    final adminScope = data['adminScope'] as Map<String, dynamic>? ?? const {};
    final scopeRole = adminScope['role']?.toString();
    final scopeZone = adminScope['zone']?.toString();
    final scopeStatus = adminScope['status']?.toString();
    final resolvedAccessProfile =
        (scopeRole != null && scopeRole.trim().isNotEmpty)
        ? AdminAccessProfile(
            userId: accessProfile.userId,
            email: accessProfile.email,
            username: accessProfile.username,
            userRole: scopeRole,
            adminRole: scopeRole,
            adminZone: (scopeZone != null && scopeZone.trim().isNotEmpty)
                ? scopeZone
                : accessProfile.adminZone,
            adminStatus: (scopeStatus != null && scopeStatus.trim().isNotEmpty)
                ? scopeStatus
                : accessProfile.adminStatus,
          )
        : accessProfile;
    final recentUsers = _asMapList(data['recentUsers']);
    final recentLogements = _asMapList(data['recentLogements']);
    final pendingOwnerPublications = _asMapList(
      data['pendingOwnerPublications'],
    );
    final pendingColocationRequests = _asMapList(
      data['pendingColocationRequests'],
    );
    final pendingLogementUpdateRequests = _asMapList(
      data['pendingLogementUpdateRequests'],
    );
    final pendingLogementDeleteRequests = _asMapList(
      data['pendingLogementDeleteRequests'],
    );
    final kpiTrends = data['kpiTrends'] as Map<String, dynamic>? ?? const {};
    final evolution = evolutionData;
    final hasDailyRows = evolutionRows.isNotEmpty;
    final approvalInsight =
        data['approvalInsight'] as Map<String, dynamic>? ?? const {};
    final actionRequired =
        data['actionRequired'] as Map<String, dynamic>? ?? const {};
    final rejectionAnalysis = rejectionAnalysisData;
    final zoneStats = _asMapList(data['zoneStats']);
    final zonesAsList = <Map<String, dynamic>>[
      {
        'zoneName': 'Nord',
        ...((zonesData['north'] as Map<String, dynamic>?) ?? const {}),
      },
      {
        'zoneName': 'Centre',
        ...((zonesData['center'] as Map<String, dynamic>?) ?? const {}),
      },
      {
        'zoneName': 'Sud',
        ...((zonesData['south'] as Map<String, dynamic>?) ?? const {}),
      },
    ];
    final effectiveZoneStats = zoneStats.isNotEmpty ? zoneStats : zonesAsList;
    final chartLabels = _parseStringList(chartData['labels']);
    final chartUsers = _parseIntList(chartData['users']);
    final chartProperties = _parseIntList(chartData['properties']);
    final hasChartArrays =
        chartLabels.isNotEmpty &&
        chartUsers.length == chartLabels.length &&
        chartProperties.length == chartLabels.length;

    final averagePrice = recentLogements.isEmpty
        ? 0.0
        : recentLogements.fold<double>(
                0,
                (sum, item) => sum + _toDouble(item['price']),
              ) /
              recentLogements.length;

    final approvedCount = _parseInt(
      summaryData['approved'] ??
          statsData['approvedLogements'] ??
          data['approvedLogementCount'] ??
          data['activeListingsCount'],
    );
    final rejectedCount = _parseInt(
      summaryData['rejected'] ??
          statsData['rejectedLogements'] ??
          data['rejectedLogementCount'] ??
          data['suspiciousListingsCount'],
    );
    final approvalRatePercent = _parseInt(
      summaryData['approvalRate'] ??
          statsData['approvalRate'] ??
          statsData['approvalRatePercent'],
    );
    final rejectionRatePercent = _parseInt(
      summaryData['rejectionRate'] ??
          statsData['rejectionRate'] ??
          statsData['rejectionRatePercent'],
    );
    final totalPropsCount = _parseInt(
      statsData['totalLogements'] ??
          statsData['totalProps'] ??
          data['logementCount'] ??
          data['listingsCount'],
    );
    final studentUsersCount = _parseInt(
      statsData['totalStudents'] ??
          statsData['studentUsers'] ??
          data['studentCount'],
    );
    final pendingCount = _parseInt(
      summaryData['pending'] ??
          statsData['pendingLogements'] ??
          actionRequired['pendingLogements'],
    );
    final newUsersCount = _parseInt(
      summaryData['newUsers'] ??
          statsData['newUsers'] ??
          evolution['usersWeekCount'],
    );
    final newPropertiesCount = _parseInt(
      summaryData['newProperties'] ??
          statsData['newLogements'] ??
          evolution['logementsAddedWeek'],
    );
    final totalOwnersCount = _parseInt(
      statsData['totalOwners'] ?? data['ownerCount'],
    );
    final smartInsightsRaw = insightsData.isNotEmpty
        ? insightsData
        : _asMapList(statsData['smartInsights'] ?? data['smartInsights']);

    final dashboard = AdminDashboardData(
      accessProfile: resolvedAccessProfile,
      totalProperties: totalPropsCount,
      totalFavorites: _parseInt(data['favoriteCount']),
      totalApproved: approvedCount,
      totalRejected: rejectedCount,
      ownerOffers: totalOwnersCount,
      pendingItems: pendingCount,
      totalStudents: studentUsersCount,
      averagePrice: averagePrice,
      recentActivities: _buildRecentActivities(activityData),
      approvalNotifications: _buildApprovalNotifications(
        pendingColocationRequests,
        pendingOwnerPublications,
        pendingLogementUpdateRequests,
        pendingLogementDeleteRequests,
      ),
      latestProperties: recentLogements.map(_mapLogementToProperty).toList(),
      userManagementItems: recentUsers.map(_mapUserManagementItem).toList(),
      ownerManagementItems: pendingOwnerPublications
          .where((item) => item['owner'] != null)
          .map(_mapOwnerManagementItem)
          .toList(),
      // KPI "split" rapides affichés en cartes (delta semaine/jour):
      // users, students, propriétés, pending, approuvés, rejetés.
      kpiTrends: AdminKpiTrends(
        usersDeltaWeek: _parseInt(kpiTrends['usersDeltaWeek']),
        studentsDeltaWeek: _parseInt(kpiTrends['studentsDeltaWeek']),
        propsDeltaWeek: _parseInt(kpiTrends['propsDeltaWeek']),
        pendingDeltaToday: _parseInt(kpiTrends['pendingDeltaToday']),
        approvedDeltaWeek: _parseInt(kpiTrends['approvedDeltaWeek']),
        rejectedDeltaWeek: _parseInt(kpiTrends['rejectedDeltaWeek']),
      ),
      // Dataset courbes dashboard:
      // - fallback priorité: chart arrays -> rows journalières -> champs legacy
      // - objectif: toujours avoir une série exploitable pour le graphe.
      evolution: AdminEvolutionData(
        usersGrowthPercent: _parseInt(
          evolutionSummary['usersGrowth'] ?? evolution['usersGrowthPercent'],
        ),
        usersWeekCount: newUsersCount,
        usersPreviousWeekCount: _parseInt(evolution['usersPreviousWeekCount']),
        logementsAddedWeek: newPropertiesCount,
        // Totaux hebdo: si rows journalières existent, on agrège dynamiquement.
        // Sinon fallback sur champs hebdo déjà fournis par backend.
        approvedWeek: hasDailyRows
            ? evolutionRows.fold<int>(
                0,
                (sum, item) => sum + _parseInt(item['approvedCount']),
              )
            : _parseInt(evolution['approvedWeek']),
        rejectedWeek: hasDailyRows
            ? evolutionRows.fold<int>(
                0,
                (sum, item) => sum + _parseInt(item['rejectedCount']),
              )
            : _parseInt(evolution['rejectedWeek']),
        // Labels X-axis courbe.
        dayLabels: hasChartArrays
            ? chartLabels.map(_formatDayLabel).toList()
            : hasDailyRows
            ? evolutionRows
                  .map((item) => _formatDayLabel(item['date']?.toString()))
                  .toList()
            : _parseStringList(evolution['dayLabels']),
        // Timestamps bruts alignés avec labels (utile tooltip/tri).
        dayTimestamps: hasChartArrays
            ? chartLabels
            : hasDailyRows
            ? evolutionRows
                  .map((item) => item['date']?.toString() ?? '')
                  .toList()
            : _parseStringList(evolution['dayTimestamps']),
        // Séries Y-axis (courbes) par métrique.
        // Courbe 1: nouveaux users / jour.
        usersDaily: hasChartArrays
            ? chartUsers
            : hasDailyRows
            ? evolutionRows
                  .map((item) => _parseInt(item['usersCount']))
                  .toList()
            : _parseIntList(evolution['usersDaily']),
        // Courbe 2: logements ajoutés / jour.
        logementsDaily: hasChartArrays
            ? chartProperties
            : hasDailyRows
            ? evolutionRows
                  .map((item) => _parseInt(item['logementsCount']))
                  .toList()
            : _parseIntList(evolution['logementsDaily']),
        // Courbe 3: éléments approuvés / jour.
        approvedDaily: hasDailyRows
            ? evolutionRows
                  .map((item) => _parseInt(item['approvedCount']))
                  .toList()
            : _parseIntList(evolution['approvedDaily']),
        // Courbe 4: éléments rejetés / jour.
        rejectedDaily: hasDailyRows
            ? evolutionRows
                  .map((item) => _parseInt(item['rejectedCount']))
                  .toList()
            : _parseIntList(evolution['rejectedDaily']),
      ),
      approvalInsight: AdminApprovalInsightData(
        currentRatePercent: approvalRatePercent,
        lastWeekRatePercent: _parseInt(
          statsData['lastWeekRatePercent'] ??
              approvalInsight['lastWeekRatePercent'],
        ),
        rejectionRatePercent: rejectionRatePercent,
      ),
      actionRequired: AdminActionRequiredData(
        pendingLogements: pendingCount,
        urgentActions: _parseInt(
          statsData['urgentActions'] ?? actionRequired['urgentActions'],
        ),
      ),
      rejectionAnalysis: rejectionAnalysis
          .map(
            (item) => AdminRejectionReasonData(
              reason: item['reason']?.toString() ?? 'Autre',
              count: _parseInt(item['count']),
              percent: _parseInt(item['percentage'] ?? item['percent']),
            ),
          )
          .toList(),
      zoneStats: effectiveZoneStats
          .map(
            (item) => AdminZoneStatData(
              zone:
                  item['zoneName']?.toString() ??
                  item['zone']?.toString() ??
                  '-',
              activeLogements: _parseInt(
                item['activeLogements'] ?? item['active'],
              ),
              pendingLogements: _parseInt(
                item['pendingLogements'] ?? item['pending'],
              ),
              rejectedLogements: _parseInt(
                item['rejectedLogements'] ?? item['rejected'],
              ),
            ),
          )
          .toList(),
      smartInsights: smartInsightsRaw
          .map(
            (item) => AdminSmartInsightData(
              type: item['type']?.toString() ?? 'good',
              message:
                  item['message']?.toString() ??
                  'System performance is stable.',
              recommendation: item['recommendation']?.toString(),
            ),
          )
          .toList(),
      smartInsight:
          data['smartInsight']?.toString() ??
          'Aucune donnée analytique disponible pour le moment.',
    );

    _cachedDashboard = dashboard;
    _cachedDashboardAt = now;
    _cachedDashboardKey = cacheKey;
    return dashboard;
  }

  @override
  Future<AdminAccessProfile> fetchAccessProfile() async {
    final token = await _getAdminToken();
    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/me'],
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    final data = body['data'] as Map<String, dynamic>? ?? const {};

    return AdminAccessProfile(
      userId: _parseInt(data['id']),
      email: data['email']?.toString() ?? '',
      username: data['username']?.toString(),
      userRole: data['user_role']?.toString() ?? 'admin',
      adminRole: data['admin_role']?.toString() ?? 'admin',
      adminZone: data['admin_zone']?.toString(),
      adminStatus: data['admin_status']?.toString() ?? 'active',
    );
  }
  Future<AdminAccessProfile> _fetchAccessProfileSafe() async {
    try {
      return await fetchAccessProfile();
    } catch (_) {
      final savedSession = await _authRepository.getSavedSession();
      final restoredSession =
          savedSession ?? await _authRepository.restoreSession();
      final role = restoredSession?.userRole.toLowerCase() ?? 'admin';
      return AdminAccessProfile(
        userId: restoredSession?.userId ?? 0,
        email: restoredSession?.email ?? '',
        username: restoredSession?.username,
        userRole: role,
        adminRole: role == 'super_admin' ? 'super_admin' : 'admin',
      );
    }
  }

  @override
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

  @override
  Future<void> createOwner({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
    String? agencyName,
    String? address,
    String? ownerZone,
  }) async {
    final fullName = [
      prenom.trim(),
      nom.trim(),
    ].where((value) => value.isNotEmpty).join(' ').trim();

    await _postAuthorized(
      path: '/owners',
      body: {
        'email': email.trim(),
        'password': password,
        'phone': phone.trim(),
        'address': address?.trim(),
        if (ownerZone != null && ownerZone.trim().isNotEmpty)
          'owner_zone': ownerZone.trim().toLowerCase(),
        'agencyName': (agencyName?.trim().isNotEmpty ?? false)
            ? agencyName!.trim()
            : (fullName.isEmpty ? nom.trim() : fullName),
      },
    );
  }

  @override
  Future<void> createAdmin({
    required String username,
    required String email,
    required String password,
    required String zone,
    bool active = true,
  }) async {
    final token = await _getAdminToken();
    final normalizedZone = zone.trim().toLowerCase();

    final response = await _postWithFallback(
      token: token,
      paths: const ['/admin/users'],
      body: {
        'username': username.trim(),
        'email': email.trim(),
        'password': password,
        'user_role': 'admin',
        'admin_role': 'admin',
        'admin_zone': normalizedZone,
        'admin_status': active ? 'active' : 'inactive',
        'blocked': false,
        'confirmed': true,
      },
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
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
    _invalidateDashboardCache();
  }
  List<AdminActivityData> _buildRecentActivities(
    List<Map<String, dynamic>> activityRows,
  ) {
    if (activityRows.isEmpty) {
      return const [
        AdminActivityData(
          type: 'empty',
          title: 'Aucune activite recente',
          subtitle: 'No activity yet',
        ),
      ];
    }

    final items =
        activityRows
            .map(
              (row) => AdminActivityData(
                type: _normalizeActivityType(row['type'] ?? row['action']),
                title:
                    row['label']?.toString() ??
                    _activityLabel(row['type'] ?? row['action']),
                subtitle: _relativeTime(
                  row['createdAt']?.toString() ?? row['date']?.toString(),
                ),
                createdAt:
                    row['createdAt']?.toString() ?? row['date']?.toString(),
              ),
            )
            .toList()
          ..sort((a, b) {
            final aTime =
                DateTime.tryParse(a.createdAt ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final bTime =
                DateTime.tryParse(b.createdAt ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            return bTime.compareTo(aTime);
          });

    return items.take(5).toList();
  }
  String _normalizeActivityType(dynamic rawAction) {
    final action = rawAction?.toString().toUpperCase().trim() ?? '';
    switch (action) {
      case 'USER_CREATE':
        return 'USER_CREATE';
      case 'LOGEMENT_CREATE':
        return 'LOGEMENT_CREATE';
      case 'LOGEMENT_DELETE':
        return 'LOGEMENT_DELETE';
      case 'LOGEMENT_APPROVE':
      case 'PUBLICATION_APPROVE':
        return 'LOGEMENT_APPROVE';
      case 'LOGEMENT_REJECT':
      case 'PUBLICATION_REJECT':
        return 'LOGEMENT_REJECT';
      case 'USER_BLOCK':
        return 'USER_BLOCK';
      case 'ADMIN_ACTIVATE':
        return 'ADMIN_ACTIVATE';
      case 'ADMIN_DEACTIVATE':
        return 'ADMIN_DEACTIVATE';
      case 'PAYMENT_PENDING':
        return 'PAYMENT_PENDING';
      case 'PAYMENT_SUCCEEDED':
        return 'PAYMENT_SUCCEEDED';
      case 'PAYMENT_REJECTED':
        return 'PAYMENT_REJECTED';
      case 'PAYMENT_FAILED':
        return 'PAYMENT_FAILED';
      case 'PAYMENT_CANCELLED':
        return 'PAYMENT_CANCELLED';
      default:
        return action;
    }
  }
  String _activityLabel(dynamic rawAction) {
    switch (_normalizeActivityType(rawAction)) {
      case 'USER_CREATE':
        return 'Nouvel utilisateur';
      case 'LOGEMENT_CREATE':
        return 'Logement ajoute';
      case 'LOGEMENT_DELETE':
        return 'Logement supprime';
      case 'LOGEMENT_APPROVE':
        return 'Logement approuve';
      case 'LOGEMENT_REJECT':
        return 'Logement rejete';
      case 'USER_BLOCK':
        return 'Utilisateur bloque';
      case 'ADMIN_ACTIVATE':
        return 'Admin active';
      case 'ADMIN_DEACTIVATE':
        return 'Admin desactive';
      case 'PAYMENT_PENDING':
        return 'Paiement en attente';
      case 'PAYMENT_SUCCEEDED':
        return 'Paiement confirme';
      case 'PAYMENT_REJECTED':
        return 'Paiement refuse';
      case 'PAYMENT_FAILED':
        return 'Paiement echoue';
      case 'PAYMENT_CANCELLED':
        return 'Paiement annule';
      default:
        return 'Activite admin';
    }
  }
  String _relativeTime(String? isoDate) {
    final parsed = DateTime.tryParse(isoDate ?? '');
    if (parsed == null) return 'a l instant';
    final now = DateTime.now().toUtc();
    final activity = parsed.toUtc();
    final diff = now.difference(activity);

    if (diff.inSeconds < 60) return 'il y a quelques secondes';
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
    if (diff.inDays < 7) return 'il y a ${diff.inDays} j';
    return 'il y a ${(diff.inDays / 7).floor()} sem';
  }
  List<AdminApprovalData> _buildApprovalNotifications(
    List<Map<String, dynamic>> pendingColocationRequests,
    List<Map<String, dynamic>> pendingOwnerPublications,
    List<Map<String, dynamic>> pendingLogementUpdateRequests,
    List<Map<String, dynamic>> pendingLogementDeleteRequests,
  ) {
    final items = <AdminApprovalData>[];

    for (final publication in pendingOwnerPublications) {
      final ownerName = _nestedUserName(publication['owner']);
      final title = publication['title']?.toString().trim();
      final city = publication['city']?.toString().trim();
      items.add(
        AdminApprovalData(
          title: 'Publication owner',
          subtitle:
              '${ownerName.isNotEmpty ? ownerName : 'Owner'}: ${title?.isNotEmpty == true ? title : 'Annonce'}'
              '${city?.isNotEmpty == true ? ' • $city' : ''}',
          status: 'pending',
          target: 'owner_publication',
        ),
      );
    }

    for (final request in pendingLogementUpdateRequests) {
      final logement = request['logement'] as Map<String, dynamic>? ?? const {};
      final requestOwner =
          request['owner'] as Map<String, dynamic>? ?? const {};
      final ownerName = _nestedUserName(
        requestOwner.isNotEmpty ? requestOwner : logement['owner'],
      );
      final logementTitle = logement['title']?.toString().trim();
      items.add(
        AdminApprovalData(
          title: 'Modification logement',
          subtitle:
              '${ownerName.isNotEmpty ? ownerName : 'Owner'}: ${logementTitle?.isNotEmpty == true ? logementTitle : 'Logement'}',
          status: 'pending',
          target: 'logement_update',
        ),
      );
    }

    for (final request in pendingLogementDeleteRequests) {
      final logement = request['logement'] as Map<String, dynamic>? ?? const {};
      final requestOwner =
          request['owner'] as Map<String, dynamic>? ?? const {};
      final ownerName = _nestedUserName(
        requestOwner.isNotEmpty ? requestOwner : logement['owner'],
      );
      final logementTitle = logement['title']?.toString().trim();
      items.add(
        AdminApprovalData(
          title: 'Suppression logement',
          subtitle:
              '${ownerName.isNotEmpty ? ownerName : 'Owner'}: ${logementTitle?.isNotEmpty == true ? logementTitle : 'Logement'}',
          status: 'pending',
          target: 'logement_delete',
        ),
      );
    }

    for (final request in pendingColocationRequests) {
      final moderationAction = request['moderationAction']
          ?.toString()
          .trim()
          .toLowerCase();
      final createdAt = request['createdAt']?.toString();
      final updatedAt = request['updatedAt']?.toString();
      final isUpdated =
          moderationAction == 'update' ||
          (createdAt != null &&
              updatedAt != null &&
              createdAt.isNotEmpty &&
              updatedAt.isNotEmpty &&
              createdAt != updatedAt);
      final isDelete = moderationAction == 'delete';
      final title = isDelete
          ? 'Suppression publication'
          : isUpdated
          ? 'Modification publication'
          : 'Publication etudiant';
      final studentName = request['name']?.toString().trim().isNotEmpty == true
          ? request['name'].toString().trim()
          : _nestedUserName(request['user']);
      final city = request['city']?.toString().trim();
      final logementType = request['logementType']?.toString().trim();
      items.add(
        AdminApprovalData(
          title: title,
          subtitle:
              '${studentName.isNotEmpty ? studentName : 'Etudiant'}: '
              '${city?.isNotEmpty == true
                  ? city
                  : logementType?.isNotEmpty == true
                  ? logementType
                  : 'publication colocation'}',
          status: 'pending',
          target: 'colocation',
        ),
      );
    }

    if (items.isEmpty) {
      return const [
        AdminApprovalData(
          title: 'Aucune demande en attente',
          subtitle: 'Les validations admin apparaitront ici',
          status: 'approved',
          target: 'none',
        ),
      ];
    }

    return items.take(12).toList();
  }
  AdminUserManagementData _mapUserManagementItem(Map<String, dynamic> user) {
    final userRole = user['user_role']?.toString().toLowerCase() ?? '';
    final adminStatus = user['admin_status']?.toString().toLowerCase();
    final isAdminUser = userRole == 'admin' || userRole == 'super_admin';
    final statusLabel = isAdminUser
        ? (adminStatus == 'inactive' ? 'Inactif' : 'Actif')
        : (user['blocked'] == true ? 'Bloque' : 'Actif');

    return AdminUserManagementData(
      userId: _parseInt(user['id']),
      name: _displayUserName(user),
      email: user['email']?.toString() ?? 'Email indisponible',
      role: _roleLabel(user['user_role']),
      status: statusLabel,
      zone: user['admin_zone']?.toString(),
      lastActivityAt: user['last_admin_activity_at']?.toString(),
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

  @override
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
    _invalidateDashboardCache();
  }

  @override
  Future<void> rejectLogement(int logementId, {required String reason}) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('Le motif de refus est obligatoire');
    }
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: [
        '/admin/properties/$logementId/validate',
        '/admin/logements/$logementId/reject',
      ],
      body: {'approved': false, 'reason': trimmedReason},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  // Users Management
  @override
  Future<Map<String, dynamic>> getUsers({
    String? role,
    bool? blocked,
    String? adminStatus,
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
      'messagesLimit': '500',
    };
    if (role != null) {
      params['user_role'] = role;
    }
    if (blocked != null) {
      params['blocked'] = blocked.toString();
    }
    if (adminStatus != null && adminStatus.trim().isNotEmpty) {
      params['admin_status'] = adminStatus.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/users'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  @override
  Future<Map<String, dynamic>> getAuditLogs({
    int page = 0,
    int pageSize = 25,
    String? action,
    String? status,
    String? targetType,
    int? adminUserId,
    String? adminZone,
    String? dateFrom,
    String? dateTo,
    String? search,
  }) async {
    final token = await _getAdminToken();
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (action != null && action.trim().isNotEmpty) {
      params['action'] = action.trim();
    }
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }
    if (targetType != null && targetType.trim().isNotEmpty) {
      params['targetType'] = targetType.trim();
    }
    if (adminUserId != null && adminUserId > 0) {
      params['adminUser'] = adminUserId.toString();
    }
    if (adminZone != null && adminZone.trim().isNotEmpty) {
      params['admin_zone'] = adminZone.trim().toLowerCase();
    }
    if (dateFrom != null && dateFrom.trim().isNotEmpty) {
      params['date_from'] = dateFrom.trim();
    }
    if (dateTo != null && dateTo.trim().isNotEmpty) {
      params['date_to'] = dateTo.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/audit-logs'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  @override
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

  @override
  Future<void> updateUser(int userId, Map<String, dynamic> data) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/users/$userId'],
      body: {'data': data},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> deleteUser(int userId, {required String reason}) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('Le motif est obligatoire');
    }
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: ['/admin/users/$userId'],
      queryParameters: {'reason': trimmedReason},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> blockUser(int userId, bool blocked, {String? reason}) async {
    final trimmedReason = reason?.trim() ?? '';
    if (blocked && trimmedReason.isEmpty) {
      throw Exception('Le motif est obligatoire pour désactiver un compte');
    }
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/users/$userId/status', '/admin/users/$userId/block'],
      body: {
        'status': blocked ? 'suspended' : 'active',
        'blocked': blocked,
        if (trimmedReason.isNotEmpty) 'reason': trimmedReason,
      },
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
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
    _invalidateDashboardCache();
  }

  // Logements Management
  @override
  Future<Map<String, dynamic>> getLogements({
    String? city,
    String? moderationStatus,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final apiPage = page + 1;
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': apiPage.toString(),
      'pageSize': pageSize.toString(),
    };
    if (city != null && city.trim().isNotEmpty) {
      params['city'] = city.trim();
    }
    if (moderationStatus != null) {
      params['moderationStatus'] = moderationStatus;
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/properties', '/admin/logements'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    final list = _asMapList(body['data']);
    final isPendingFilter = (moderationStatus ?? '').trim().toLowerCase() == 'pending';
    if (isPendingFilter && list.isEmpty) {
      final dashboardResponse = await _getWithFallback(
        token: token,
        paths: const ['/admin/dashboard'],
        queryParameters: const {'period': '7d'},
      );
      final dashboardBody = _decodeBody(dashboardResponse);
      _ensureSuccess(dashboardResponse, dashboardBody);
      final dashboardData =
          dashboardBody['data'] as Map<String, dynamic>? ?? const {};
      final pendingPublications = _asMapList(
        dashboardData['pendingOwnerPublications'],
      );
      final mapped = pendingPublications
          .map(_mapPendingPublicationToLogementItem)
          .toList();
      return {
        'data': mapped,
        'meta': {
          'pagination': {
            'total': mapped.length,
            'pageSize': pageSize,
            'start': page * pageSize,
          },
        },
      };
    }
    return body;
  }

  Map<String, dynamic> _mapPendingPublicationToLogementItem(
    Map<String, dynamic> publication,
  ) {
    final owner = publication['owner'] as Map<String, dynamic>? ?? const {};
    return {
      'id': _parseInt(publication['id']),
      'title': publication['title']?.toString() ?? 'Annonce',
      'city': publication['city']?.toString() ?? 'Ville inconnue',
      'price': _parseInt(publication['price']),
      'details': publication['details']?.toString() ?? 'logement',
      'moderationStatus': 'pending',
      'owner': owner,
      'zone': publication['zone'],
      'wilaya': publication['wilaya'],
      'location': publication['location'],
    };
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

  @override
  Future<void> updateLogement(int logementId, Map<String, dynamic> data) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/properties/$logementId', '/admin/logements/$logementId'],
      body: {'data': data, ...data},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> deleteLogement(int logementId, {String? reason}) async {
    final trimmedReason = reason?.trim();
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: ['/admin/properties/$logementId', '/admin/logements/$logementId'],
      queryParameters: (trimmedReason != null && trimmedReason.isNotEmpty)
          ? {'reason': trimmedReason}
          : null,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<Map<String, dynamic>> getLogementUpdateRequests({
    String? status,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final apiPage = page + 1;
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': apiPage.toString(),
      'pageSize': pageSize.toString(),
    };
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/logement-update-requests'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  @override
  Future<Map<String, dynamic>> getLogementDeleteRequests({
    String? status,
    String? search,
    int page = 0,
    int pageSize = 25,
  }) async {
    final token = await _getAdminToken();
    final apiPage = page + 1;
    final params = <String, String>{
      '_start': (page * pageSize).toString(),
      '_limit': pageSize.toString(),
      'page': apiPage.toString(),
      'pageSize': pageSize.toString(),
    };
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/logement-delete-requests'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  @override
  Future<void> approveLogementUpdateRequest(int requestId) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/logement-update-requests/$requestId/approve'],
      body: const {},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> approveLogementDeleteRequest(int requestId) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/logement-delete-requests/$requestId/approve'],
      body: const {},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> rejectLogementUpdateRequest(
    int requestId, {
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('Le motif de refus est obligatoire');
    }
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/logement-update-requests/$requestId/reject'],
      body: {'reason': trimmedReason},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> rejectLogementDeleteRequest(
    int requestId, {
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('Le motif de refus est obligatoire');
    }
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/admin/logement-delete-requests/$requestId/reject'],
      body: {'reason': trimmedReason},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  // Reports Management
  @override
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
    if (status != null) {
      params['status'] = status;
    }
    if (type != null) {
      params['type'] = type;
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/reports'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  @override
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

  @override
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
  @override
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
    if (logementId != null) {
      params['logement'] = logementId.toString();
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }
    final response = await _getWithFallback(
      token: token,
      paths: const ['/admin/reviews'],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body;
  }

  @override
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
  @override
  Future<AdminStudentPublicationPage> getColocationRequests({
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
    if (status != null) {
      params['status'] = status;
    }

    final response = await _getWithFallback(
      token: token,
      paths: const [
        '/colocation-posts/pending',
        '/admin/colocations/requests',
        '/admin/roommates',
      ],
      queryParameters: params,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return AdminStudentPublicationMapper.fromListResponse(
      body,
      fallbackStart: page * pageSize,
      fallbackPageSize: pageSize,
    );
  }

  @override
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

  @override
  Future<void> updateColocationPost(
    int postId,
    Map<String, dynamic> data,
  ) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: ['/colocation-posts/$postId/admin-update'],
      body: data,
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> deleteColocationPost(
    int postId, {
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('Le motif de suppression est obligatoire');
    }
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: ['/colocation-posts/$postId/admin-delete'],
      queryParameters: {'reason': trimmedReason},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> approveColocationRequest(int requestId) async {
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: [
        '/colocation-posts/$requestId/approve',
        '/admin/colocations/requests/$requestId/approve',
      ],
      body: const {},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  @override
  Future<void> rejectColocationRequest(
    int requestId, {
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('Le motif de refus est obligatoire');
    }
    final token = await _getAdminToken();
    final response = await _putWithFallback(
      token: token,
      paths: [
        '/colocation-posts/$requestId/reject',
        '/admin/colocations/requests/$requestId/reject',
      ],
      body: {'reason': trimmedReason},
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    _invalidateDashboardCache();
  }

  // Conversations Management
  @override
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

  @override
  Future<void> deleteMessage(int messageId) async {
    final token = await _getAdminToken();
    final response = await _deleteWithFallback(
      token: token,
      paths: ['/admin/messages/$messageId'],
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }
  AdminPropertyData _mapLogementToProperty(Map<String, dynamic> item) {
    final logementId = _parseInt(item['id']);
    final owner = item['owner'] as Map<String, dynamic>? ?? const {};
    final reviews = _asMapList(item['reviews']);
    final images = _asMapList(item['images']);

    return AdminPropertyData(
      id: logementId.toString(),
      logementId: logementId,
      nom: item['title']?.toString() ?? 'Logement',
      type: _mapPropertyType(item['details']?.toString()),
      lieu: item['city']?.toString().trim().isNotEmpty == true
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
  String _roleLabel(dynamic value) {
    switch ((value ?? '').toString().toLowerCase()) {
      case 'super_admin':
        return 'Super Admin';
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
  List<int> _parseIntList(dynamic value) {
    if (value is! List) return const [];
    return value.map(_parseInt).toList();
  }
  List<String> _parseStringList(dynamic value) {
    if (value is! List) return const [];
    return value.map((item) => item?.toString() ?? '').toList();
  }
  String _formatDayLabel(String? isoDate) {
    final parsed = DateTime.tryParse(isoDate ?? '');
    if (parsed == null) return '--/--';
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    return '$day/$month';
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
