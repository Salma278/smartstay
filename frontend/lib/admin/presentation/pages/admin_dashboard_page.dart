/*
 *  Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran admin: gere les interactions utilisateur et affiche les donnees metier.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_admin_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_zone_resource_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_view_audit_logs_usecase.dart';
import 'package:smartstay/admin/domain/usecases/create_admin_usecase.dart';
import 'package:smartstay/admin/domain/usecases/create_owner_usecase.dart';
import 'package:smartstay/admin/domain/usecases/create_student_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_dashboard_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_user_usecase.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/admin/presentation/pages/audit_logs_page.dart';
import 'package:smartstay/admin/presentation/pages/colocation_requests_page.dart';
import 'package:smartstay/admin/presentation/pages/conversations_management_page.dart';
import 'package:smartstay/admin/presentation/pages/logements_management_page.dart';
import 'package:smartstay/admin/presentation/pages/payments_management_page.dart';
import 'package:smartstay/admin/presentation/pages/reviews_management_page.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/admin/presentation/pages/users_management_page.dart';
import 'package:smartstay/admin/widgets/delete_logement_reason_dialog.dart';
import 'package:smartstay/admin/widgets/reject_logement_dialog.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/model/auth/domain/usecases/clear_session_use_case.dart';
import 'package:smartstay/core/utils/password_policy.dart';
import 'package:smartstay/services/chat/firebase_push_service.dart';
import 'package:smartstay/views/home/add_listing_page.dart';
import 'package:smartstay/views/home/property.dart';

const Color _primaryColor = AppColors.primary;
const Color _bgColor = AppColors.hexFFF5F7FB;
const Color _textDark = AppColors.titleDark;
const Color _textGrey = AppColors.muted;
const Color _sidebarIcon = AppColors.hexFF6B7280;

enum _ModerationIntent { details, approve, reject }

enum _DashboardPeriod { today, sevenDays, thirtyDays, custom }

// Widget page: point d'entree de cet ecran admin.
class AdminDashboardPage extends StatefulWidget {
  AdminDashboardPage({
    super.key,
    this.produits = const [],
    this.publications = const [],
    GetAdminDashboardUseCase? getAdminDashboardUseCase,
    ApproveLogementUseCase? approveLogementUseCase,
    RejectLogementUseCase? rejectLogementUseCase,
    CreateStudentUseCase? createStudentUseCase,
    CreateOwnerUseCase? createOwnerUseCase,
    CreateAdminUseCase? createAdminUseCase,
    CanManageAdminUseCase? canManageAdminUseCase,
    CanViewAuditLogsUseCase? canViewAuditLogsUseCase,
    CanManageZoneResourceUseCase? canManageZoneResourceUseCase,
    UpdateUserUseCase? updateUserUseCase,
    DeleteUserUseCase? deleteUserUseCase,
    DeleteLogementUseCase? deleteLogementUseCase,
    UpdateLogementUseCase? updateLogementUseCase,
    ClearSessionUseCase? clearSessionUseCase,
  }) : _getAdminDashboardUseCase =
           getAdminDashboardUseCase ??
           InjectionContainer.I.admin.getAdminDashboardUseCase,
       _approveLogementUseCase =
           approveLogementUseCase ??
           InjectionContainer.I.admin.approveLogementUseCase,
       _rejectLogementUseCase =
           rejectLogementUseCase ??
           InjectionContainer.I.admin.rejectLogementUseCase,
       _createStudentUseCase =
           createStudentUseCase ??
           InjectionContainer.I.admin.createStudentUseCase,
       _createOwnerUseCase =
           createOwnerUseCase ?? InjectionContainer.I.admin.createOwnerUseCase,
       _createAdminUseCase =
           createAdminUseCase ?? InjectionContainer.I.admin.createAdminUseCase,
       _canManageAdminUseCase =
           canManageAdminUseCase ??
           InjectionContainer.I.admin.canManageAdminUseCase,
       _canViewAuditLogsUseCase =
           canViewAuditLogsUseCase ??
           InjectionContainer.I.admin.canViewAuditLogsUseCase,
       _canManageZoneResourceUseCase =
           canManageZoneResourceUseCase ??
           InjectionContainer.I.admin.canManageZoneResourceUseCase,
       _updateUserUseCase =
           updateUserUseCase ?? InjectionContainer.I.admin.updateUserUseCase,
       _deleteUserUseCase =
           deleteUserUseCase ?? InjectionContainer.I.admin.deleteUserUseCase,
       _deleteLogementUseCase =
           deleteLogementUseCase ??
           InjectionContainer.I.admin.deleteLogementUseCase,
       _updateLogementUseCase =
           updateLogementUseCase ??
           InjectionContainer.I.admin.updateLogementUseCase,
       _clearSessionUseCase =
           clearSessionUseCase ?? InjectionContainer.I.auth.clearSessionUseCase;

  final List<Property> produits;
  final List<Map<String, dynamic>> publications;
  final GetAdminDashboardUseCase _getAdminDashboardUseCase;
  final ApproveLogementUseCase _approveLogementUseCase;
  final RejectLogementUseCase _rejectLogementUseCase;
  final CreateStudentUseCase _createStudentUseCase;
  final CreateOwnerUseCase _createOwnerUseCase;
  final CreateAdminUseCase _createAdminUseCase;
  final CanManageAdminUseCase _canManageAdminUseCase;
  final CanViewAuditLogsUseCase _canViewAuditLogsUseCase;
  final CanManageZoneResourceUseCase _canManageZoneResourceUseCase;
  final UpdateUserUseCase _updateUserUseCase;
  final DeleteUserUseCase _deleteUserUseCase;
  final DeleteLogementUseCase _deleteLogementUseCase;
  final UpdateLogementUseCase _updateLogementUseCase;
  final ClearSessionUseCase _clearSessionUseCase;

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final FirebasePushService _pushService = FirebasePushService();
  final TextEditingController _headerSearchController = TextEditingController();

  int _selectedSidebarIndex = 0;
  AdminDashboardData? _dashboardData;
  String? _errorMessage;
  String _headerSearchQuery = '';
  String _managementRoleFilter = '';
  String _managementStatusFilter = '';
  String _managementZoneFilter = '';
  bool _isLoading = true;
  bool _isActionInProgress = false;
  bool _deferCharts = false;
  _ChartPayload _chartPayload = const _ChartPayload.empty();
  _DashboardPeriod _selectedPeriod = _DashboardPeriod.sevenDays;
  DateTimeRange? _customRange;
  DateTime? _lastUpdatedAt;
  Timer? _autoRefreshTimer;
  Timer? _lastUpdateTicker;
  // Execute cette etape metier puis retourne le resultat attendu.
  @override
  void initState() {
    super.initState();
    _loadDashboard(); //charge les donnees du dashboard depuis le backend et met a jour l'interface en fonction du resultat. Affiche un indicateur de chargement pendant le processus.
    _startAutoRefresh();
    _pushService
        .initialize(); //initialise le service de notifications push pour recevoir les mises a jour en temps reel
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _deferCharts = true);
    });
  }

  AdminDashboardData get dashboardData =>
      _dashboardData ??
      _buildFallbackDashboardData(); //fournit les donnees du dashboard, ou des donnees par defaut si le chargement a echoue ou n'est pas encore termine.
  AdminAccessProfile get accessProfile => dashboardData.accessProfile;
  bool get isSuperAdmin => accessProfile.isSuperAdmin;
  bool get canManageAdmins => widget._canManageAdminUseCase(accessProfile);
  bool get canViewAuditLogs => widget._canViewAuditLogsUseCase(accessProfile);

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _canManageCurrentZoneResource({String? resourceZone}) {
    return widget._canManageZoneResourceUseCase(
      accessProfile: accessProfile,
      resourceZone: resourceZone ?? accessProfile.adminZone,
    ); //verifie si l'administrateur a le droit de gerer une ressource d'une zone specifique, en comparant la zone de la ressource avec la zone de l'administrateur et les permissions associees.
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanManageAdmins() {
    if (canManageAdmins) return true;
    showAdminError(context, 'Acces reserve au super administrateur');
    return false;
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanViewAuditLogs() {
    if (canViewAuditLogs) return true;
    showAdminError(context, 'Acces reserve au super administrateur');
    return false;
  }

  // Ouvre un ecran ou une fenetre de detail pour continuer l'action.
  Future<void> _openAuditLogs({String? search}) async {
    if (!_ensureCanViewAuditLogs()) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AuditLogsPage(initialSearch: search)),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanManageZoneResource({String? resourceZone}) {
    if (_canManageCurrentZoneResource(resourceZone: resourceZone)) return true;
    showAdminError(context, 'Action interdite hors de votre zone');
    return false;
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _normalizeSearch(String value) => value.trim().toLowerCase();

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _matchesSearch(Iterable<String?> values) {
    final query = _normalizeSearch(_headerSearchQuery);
    if (query.isEmpty) return true;
    for (final raw in values) {
      final value = _normalizeSearch(raw ?? '');
      if (value.contains(query)) return true;
    }
    return false;
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _matchesFilterValue({
    required String? value,
    required String selectedFilter,
  }) {
    if (selectedFilter.isEmpty) return true;
    final normalizedValue = _normalizeSearch(value ?? '').replaceAll('_', ' ');
    final normalizedFilter = _normalizeSearch(
      selectedFilter,
    ).replaceAll('_', ' ');
    return normalizedValue.contains(normalizedFilter);
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  void _resetFilters() {
    setState(() {
      _headerSearchController.clear();
      _headerSearchQuery = '';
      _managementRoleFilter = '';
      _managementStatusFilter = '';
      _managementZoneFilter = '';
    });
    _loadDashboard(showLoader: false);
  }

  // Recupere les donnees depuis le backend puis met a jour l'etat de l'interface.
  Future<void> _loadDashboard({bool showLoader = true}) async {
    //yjib les donnees du dashboard depuis le backend en fonction de la periode selectionnee et des filtres appliques, et met a jour l'interface en fonction du resultat. Si showLoader est vrai, affiche un indicateur de chargement pendant le processus.
    if (showLoader && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final data = await widget._getAdminDashboardUseCase(
        period: _periodKey,
        from: _customRange?.start
            .toIso8601String(), //si une periode personnalisee est selectionnee, inclut les dates de debut et de fin dans la requete pour filtr
        to: _customRange?.end.toIso8601String(),
      );
      if (!mounted) return;

      setState(() {
        _dashboardData = data;
        _chartPayload = _buildChartPayload(data);
        _errorMessage = null;
        _isLoading = false;
        _lastUpdatedAt = DateTime.now();
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Failed to load dashboard data';
        _isLoading = false;
      });
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  AdminDashboardData _buildFallbackDashboardData() {
    return const AdminDashboardData(
      totalProperties: 0,
      totalFavorites: 0,
      totalApproved: 0,
      totalRejected: 0,
      ownerOffers: 0,
      pendingItems: 0,
      totalStudents: 0,
      averagePrice: 0,
      recentActivities: [],
      approvalNotifications: [],
      latestProperties: [],
      userManagementItems: [],
      ownerManagementItems: [],
    );
  }

  String get _periodKey => switch (_selectedPeriod) {
    _DashboardPeriod.today => 'today',
    _DashboardPeriod.sevenDays => '7d',
    _DashboardPeriod.thirtyDays => '30d',
    _DashboardPeriod.custom => 'custom',
  };

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  void _startAutoRefresh() {
    _autoRefreshTimer
        ?.cancel(); //annule les timers existants pour eviter les appels multiples en cas de changement rapide de periode ou de navigation
    _lastUpdateTicker?.cancel();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      //toutes les 45 secondes, rafraichit les donnees du dashboard pour assurer que l'administrateur voit des informations a jour sans avoir a le faire manuellement. Le ticker de mise a jour est egalement relance pour mettre a jour le texte de la derniere mise a jour en temps reel.
      _loadDashboard(showLoader: false);
    });
    _lastUpdateTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _lastUpdatedAt == null) return;
      setState(() {});
    });
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<void> _selectDashboardPeriod(_DashboardPeriod period) async {
    if (period == _DashboardPeriod.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime.now().subtract(const Duration(days: 365)),
        lastDate: DateTime.now(),
        initialDateRange: _customRange,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _selectedPeriod = _DashboardPeriod.custom;
        _customRange = picked;
      });
      await _loadDashboard();
      return;
    }

    setState(() {
      _selectedPeriod = period;
      if (period != _DashboardPeriod.custom) {
        _customRange = null;
      }
    });
    await _loadDashboard();
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _lastUpdateText() {
    if (_lastUpdatedAt == null) return 'Derniere mise a jour: --';
    final diff = DateTime.now().difference(_lastUpdatedAt!);
    if (diff.inSeconds < 5) return 'Derniere mise a jour: a l instant';
    if (diff.inSeconds < 60) {
      return 'Derniere mise a jour: il y a ${diff.inSeconds}s';
    }
    if (diff.inMinutes < 60) {
      return 'Derniere mise a jour: il y a ${diff.inMinutes} min';
    }
    return 'Derniere mise a jour: il y a ${diff.inHours} h';
  }

  //courbe de l’evolution des utilisateurs et logements publies sur la periode selectionnee, avec gestion des cas sans donnees ou sans activite.
  _ChartPayload _buildChartPayload(AdminDashboardData data) {
    final evolution = data.evolution;
    final usersSeries = evolution.usersDaily.map((v) => v.toDouble()).toList();
    final logementsSeries = evolution.logementsDaily
        .map((v) => v.toDouble())
        .toList();
    final labels = evolution.dayLabels;
    final timestamps =
        evolution.dayTimestamps.length == labels.length &&
            evolution.dayTimestamps.isNotEmpty
        ? evolution.dayTimestamps
        : labels;

    final normalizedLength = [
      usersSeries.length,
      logementsSeries.length,
      labels.length,
      timestamps.length,
    ].reduce((a, b) => a < b ? a : b);

    if (normalizedLength < 2) {
      return const _ChartPayload.empty();
    }

    final hasActivity =
        usersSeries.take(normalizedLength).any((v) => v > 0) ||
        logementsSeries.take(normalizedLength).any((v) => v > 0);

    if (!hasActivity) {
      return const _ChartPayload.empty();
    }

    return _ChartPayload(
      usersSeries: usersSeries.take(normalizedLength).toList(),
      logementsSeries: logementsSeries.take(normalizedLength).toList(),
      dayLabels: labels.take(normalizedLength).toList(),
      dayTimestamps: timestamps.take(normalizedLength).toList(),
      hasData: true,
    );
  }

  // Ouvre un ecran ou une fenetre de detail pour continuer l'action.
  void _openPaymentsManagement() {
    if (!mounted) return;
    setState(() => _selectedSidebarIndex = 4);
  }

  // Ouvre un ecran ou une fenetre de detail pour continuer l'action.
  Future<void> _openAddLogement() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const AddListingPage()),
    );

    if (!mounted || result == null) return;

    setState(() => _isActionInProgress = true);
    try {
      await _loadDashboard(showLoader: false);
      if (!mounted) return;

      showAdminSuccess(context, 'Logement cree avec succes');
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  // Valide l'element selectionne, puis actualise la liste.
  Future<void> _approveLogement(int logementId) async {
    if (logementId <= 0) return;
    if (!_ensureCanManageZoneResource()) return;

    setState(() => _isActionInProgress = true);
    try {
      await widget._approveLogementUseCase(logementId);
      if (!mounted) return;
      showAdminSuccess(context, 'Logement approuve avec succes');
      await _loadDashboard(showLoader: false);
    } catch (error) {
      if (!mounted) return;
      showAdminError(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  // Refuse l'element selectionne avec un motif, puis actualise la liste.
  Future<void> _rejectLogement(int logementId) async {
    if (logementId <= 0) return;
    if (!_ensureCanManageZoneResource()) return;

    final reason = await _promptRejectReason();
    if (reason == null || reason.trim().isEmpty) return;

    setState(() => _isActionInProgress = true);
    try {
      await widget._rejectLogementUseCase(logementId, reason: reason);
      if (!mounted) return;
      showAdminSuccess(context, 'Logement refuse avec succes');
      await _loadDashboard(showLoader: false);
    } catch (error) {
      if (!mounted) return;
      showAdminError(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<String?> _promptRejectReason() async {
    return showRejectLogementDialog(context);
  }

  // Ferme la session admin et redirige vers l'ecran de connexion.
  Future<void> _logoutAdmin() async {
    await widget._clearSessionUseCase();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/admin/login',
      (route) => false,
    );
  }

  int get totalProperties => dashboardData.totalProperties;

  int get totalFavorites => dashboardData.totalFavorites;

  int get totalApproved => dashboardData.totalApproved;

  int get totalRejected => dashboardData.totalRejected;

  int get ownerOffers => dashboardData.ownerOffers;

  int get pendingItems => dashboardData.pendingItems;

  int get totalStudents => dashboardData.totalStudents;

  double get averagePrice => dashboardData.averagePrice;

  int get _totalModerated => totalApproved + totalRejected;

  int get _approvalRatePercent => _totalModerated > 0
      ? ((totalApproved / _totalModerated) * 100)
            .round() //si il y a des logements moderes, calcule le pourcentage de logements approuves par rapport au total des logements moderes (approuves + refuses), sinon retourne 0 pour eviter la division par zero et indiquer qu'il n'y a pas de taux d'approbation definissable.
      : 0;

  int get _rejectionRatePercent => _totalModerated > 0
      ? ((totalRejected / _totalModerated) * 100)
            .round() //si il y a des logements moderes, calcule le pourcentage de logements refuses par rapport au total des logements moderes (approuves + refuses), sinon retourne 0 pour eviter la division par zero et indiquer qu'il n'y a pas de taux de rejet definissable.
      : 0;

  // Execute cette etape metier puis retourne le resultat attendu.
  String _weeklyTrendText(int value) {
    if (value == 0) return '0 cette semaine';
    return '${value > 0 ? '+' : ''}$value cette semaine';
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _dailyTrendText(int value) {
    if (value == 0) return '0 aujourd\'hui';
    return '${value > 0 ? '+' : ''}$value aujourd\'hui';
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _vsLastWeekText({
    required int currentValue,
    required int deltaValue,
    String suffix = 'vs semaine precedente',
  }) {
    const lowBaseThreshold = 5;
    final previousValue = currentValue - deltaValue;
    if (previousValue > 0 && previousValue < lowBaseThreshold) {
      return 'de $previousValue a $currentValue ($suffix)';
    }
    if (previousValue == 0) {
      if (currentValue == 0) return 'stable ($suffix)';
      return 'de 0 a $currentValue ($suffix)';
    }
    final percent = ((deltaValue / previousValue) * 100).round();
    final sign = percent > 0 ? '+' : '';
    return '$sign$percent% $suffix';
  }

  Color _compareColor(
    int currentValue,
    int deltaValue, {
    required bool inverse,
  }) {
    final previousValue = currentValue - deltaValue;
    if (deltaValue == 0 || previousValue == currentValue) {
      return AppColors.hexFF64748B;
    }
    final isImprovement = inverse ? deltaValue < 0 : deltaValue > 0;
    return isImprovement ? AppColors.hexFF15803D : AppColors.hexFFB91C1C;
  }

  Color _trendColor(int value, {required bool inverse}) {
    if (value == 0) return AppColors.hexFFD9E6FF;
    final isPositive = value > 0;
    if (inverse) {
      return isPositive ? AppColors.hexFFFEE2E2 : AppColors.hexFFC7EBD2;
    }
    return isPositive ? AppColors.hexFFC7EBD2 : AppColors.hexFFFEE2E2;
  }

  IconData _trendIcon(int value, {required bool inverse}) {
    if (value == 0) return Icons.horizontal_rule_rounded;
    final isPositive = value > 0;
    final up = inverse ? !isPositive : isPositive;
    return up ? Icons.trending_up_rounded : Icons.trending_down_rounded;
  }

  List<_ActivityItem> get recentActivities {
    final items = dashboardData.recentActivities.map((item) {
      switch (item.type.toUpperCase()) {
        case 'USER_CREATE':
          return _ActivityItem(
            icon: Icons.person_add_alt_1_rounded,
            iconColor: AppColors.hexFF2563EB,
            iconBackground: AppColors.hexFFE8F0FF,
            title: item.title,
            subtitle: item.subtitle,
            onTap: canViewAuditLogs
                ? () => _openAuditLogs(search: 'USER_CREATE')
                : null,
          );
        case 'LOGEMENT_CREATE':
          return _ActivityItem(
            icon: Icons.add_home_work_rounded,
            iconColor: AppColors.hexFF0EA5E9,
            iconBackground: AppColors.hexFFE8F0FF,
            title: item.title,
            subtitle: item.subtitle,
            onTap: canViewAuditLogs
                ? () => _openAuditLogs(search: 'LOGEMENT_CREATE')
                : null,
          );
        case 'LOGEMENT_DELETE':
          return _ActivityItem(
            icon: Icons.delete_outline_rounded,
            iconColor: AppColors.hexFFDC2626,
            iconBackground: AppColors.hexFFFEE2E2,
            title: item.title,
            subtitle: item.subtitle,
            onTap: canViewAuditLogs
                ? () => _openAuditLogs(search: 'LOGEMENT_DELETE')
                : null,
          );
        case 'LOGEMENT_APPROVE':
          return _ActivityItem(
            icon: Icons.check_circle_rounded,
            iconColor: AppColors.hexFF16A34A,
            iconBackground: AppColors.hexFFEAF9EF,
            title: item.title,
            subtitle: item.subtitle,
            onTap: canViewAuditLogs
                ? () => _openAuditLogs(search: 'LOGEMENT_APPROVE')
                : null,
          );
        case 'LOGEMENT_REJECT':
          return _ActivityItem(
            icon: Icons.cancel_rounded,
            iconColor: AppColors.hexFFB91C1C,
            iconBackground: AppColors.hexFFFEE2E2,
            title: item.title,
            subtitle: item.subtitle,
            onTap: canViewAuditLogs
                ? () => _openAuditLogs(search: 'LOGEMENT_REJECT')
                : null,
          );
        case 'PAYMENT_SUCCEEDED':
          return _ActivityItem(
            icon: Icons.payments_rounded,
            iconColor: AppColors.hexFF16A34A,
            iconBackground: AppColors.hexFFEAF9EF,
            title: item.title,
            subtitle: item.subtitle,
            onTap: _openPaymentsManagement,
          );
        case 'PAYMENT_REJECTED':
          return _ActivityItem(
            icon: Icons.money_off_rounded,
            iconColor: AppColors.hexFFB91C1C,
            iconBackground: AppColors.hexFFFEE2E2,
            title: item.title,
            subtitle: item.subtitle,
            onTap: _openPaymentsManagement,
          );
        case 'PAYMENT_PENDING':
          return _ActivityItem(
            icon: Icons.hourglass_top_rounded,
            iconColor: AppColors.hexFFF59E0B,
            iconBackground: AppColors.hexFFFFF7E6,
            title: item.title,
            subtitle: item.subtitle,
            onTap: _openPaymentsManagement,
          );
        case 'PAYMENT_FAILED':
        case 'PAYMENT_CANCELLED':
          return _ActivityItem(
            icon: Icons.error_outline_rounded,
            iconColor: AppColors.hexFFDC2626,
            iconBackground: AppColors.hexFFFEE2E2,
            title: item.title,
            subtitle: item.subtitle,
            onTap: _openPaymentsManagement,
          );
        default:
          return _ActivityItem(
            icon: Icons.history_rounded,
            iconColor: AppColors.hexFF64748B,
            iconBackground: AppColors.hexFFF1F5F9,
            title: item.title,
            subtitle: item.subtitle,
            onTap: canViewAuditLogs
                ? () => _openAuditLogs(search: item.type)
                : null,
          );
      }
    }).toList();

    if (items.isEmpty) {
      return const [
        _ActivityItem(
          icon: Icons.history_rounded,
          iconColor: AppColors.primary,
          iconBackground: AppColors.hexFFE8F0FF,
          title: 'Aucune activite recente',
          subtitle: 'Les nouvelles annonces apparaitront ici',
        ),
      ];
    }

    return items.take(3).toList();
  }

  List<_NotificationItem> get approvalNotifications {
    return dashboardData.approvalNotifications
        .map(
          (item) => _NotificationItem(
            title: item.title,
            subtitle: item.subtitle,
            target: item.target,
            stateColor: item.status == 'pending'
                ? AppColors.hexFFF59E0B
                : AppColors.hexFF22C55E,
            icon: item.status == 'pending'
                ? Icons.pending_actions_rounded
                : Icons.check_circle_rounded,
            iconBackground: item.status == 'pending'
                ? AppColors.hexFFFFF4DE
                : AppColors.hexFFE9F8EF,
          ),
        )
        .toList();
  }

  // Ouvre un ecran ou une fenetre de detail pour continuer l'action.
  void _openApprovalNotificationTarget(String target) {
    switch (target) {
      case 'colocation':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ColocationRequestsPage()),
        );
        return;
      case 'owner_publication':
      case 'logement_update':
      case 'logement_delete':
      default:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LogementsManagementPage()),
        );
        return;
    }
  }

  List<Property> get latestProperties =>
      dashboardData.latestProperties.map(_toProperty).toList();

  List<_UserManagementItem> get userManagementItems {
    if (dashboardData.userManagementItems.isEmpty) {
      return const [
        _UserManagementItem(
          userId: 0,
          name: 'Aucun utilisateur',
          email: 'Aucune donnee disponible',
          role: 'Etudiant',
          status: 'Inactif',
          statusColor: AppColors.hexFF9CA3AF,
        ),
      ];
    }

    return dashboardData.userManagementItems.map((user) {
      final isActive = user.status.toLowerCase() == 'actif';
      final isBlocked = user.status.toLowerCase() == 'bloque';
      return _UserManagementItem(
        userId: user.userId,
        name: user.name,
        email: user.email,
        role: user.role,
        status: user.status,
        zone: user.zone,
        statusColor: isBlocked
            ? AppColors.hexFFFF5B5B
            : isActive
            ? AppColors.hexFF22C55E
            : AppColors.hexFFF59E0B,
      );
    }).toList();
  }

  List<_OwnerManagementItem> get ownerManagementItems {
    if (dashboardData.ownerManagementItems.isEmpty) {
      return const [
        _OwnerManagementItem(
          logementId: 0,
          ownerName: 'Aucun proprietaire',
          propertyTitle: 'Aucune publication',
          city: 'Aucune ville',
          status: 'Vide',
          statusColor: AppColors.hexFF9CA3AF,
          amount: '-',
          property: null,
        ),
      ];
    }

    return dashboardData.ownerManagementItems.map((item) {
      final status = item.status.toLowerCase();
      return _OwnerManagementItem(
        logementId: item.logementId,
        ownerName: item.ownerName,
        propertyTitle: item.propertyTitle,
        city: item.city,
        status: item.status,
        statusColor: status == 'approuve'
            ? AppColors.hexFF22C55E
            : status == 'rejete'
            ? AppColors.hexFFFF5B5B
            : AppColors.hexFFF59E0B,
        amount: item.amount,
        property: item.property != null ? _toProperty(item.property!) : null,
      );
    }).toList();
  }

  List<_UserManagementItem> get filteredUserManagementItems {
    final base = userManagementItems;
    final filtered = base.where((item) {
      if (item.userId <= 0) return false;
      final matchesSearch = _matchesSearch([item.name, item.email, item.role]);
      final matchesRole = _matchesFilterValue(
        value: item.role,
        selectedFilter: _managementRoleFilter,
      );
      final matchesStatus = _matchesFilterValue(
        value: item.status,
        selectedFilter: _managementStatusFilter,
      );
      final matchesZone = _matchesFilterValue(
        value: item.zone,
        selectedFilter: _managementZoneFilter,
      );
      return matchesSearch && matchesRole && matchesStatus && matchesZone;
    }).toList();
    return filtered;
  }

  List<_OwnerManagementItem> get filteredOwnerManagementItems {
    final base = ownerManagementItems;
    return base.where((item) {
      if (item.logementId <= 0) return false;
      final matchesSearch = _matchesSearch([
        item.ownerName,
        item.propertyTitle,
        item.city,
      ]);
      final matchesStatus = _matchesFilterValue(
        value: item.status,
        selectedFilter: _managementStatusFilter,
      );
      final matchesZone = _matchesFilterValue(
        value: item.city,
        selectedFilter: _managementZoneFilter,
      );
      return matchesSearch && matchesStatus && matchesZone;
    }).toList();
  }

  Property _toProperty(AdminPropertyData property) {
    return Property(
      id: property.id,
      logementId: property.logementId,
      nom: property.nom,
      type: property.type,
      lieu: property.lieu,
      prix: property.prix,
      note: property.note,
      imageUrl: property.imageUrl,
      imageUrls: property.imageUrls,
      description: property.description,
      distance: property.distance,
      facilities: property.facilities,
      favorite: property.favorite,
      favoriteId: property.favoriteId,
      ownerId: property.ownerId,
      address: property.address,
      availableNow: property.availableNow,
      availableFrom: property.availableFrom,
      availableTo: property.availableTo,
      rules: property.rules,
      latitude: property.latitude,
      longitude: property.longitude,
      rooms: property.rooms,
      campusDistanceKm: property.campusDistanceKm,
      roommateCount: property.roommateCount,
      preferredGender: property.preferredGender,
      smokingAllowed: property.smokingAllowed,
      petsAllowed: property.petsAllowed,
      amenities: property.amenities,
      reviewCount: property.reviewCount,
    );
  }

  // Ouvre un ecran ou une fenetre de detail pour continuer l'action.
  Future<void> _openModerationSheet(
    _OwnerManagementItem item, {
    _ModerationIntent initialIntent = _ModerationIntent.details,
  }) async {
    final property = item.property;
    if (property == null) return;

    final result = await showModalBottomSheet<_ModerationIntent>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (context) =>
          _OwnerPublicationSheet(item: item, initialIntent: initialIntent),
    );

    if (!mounted || result == null) return;

    if (result == _ModerationIntent.approve) {
      await _approveLogement(item.logementId);
    } else if (result == _ModerationIntent.reject) {
      await _rejectLogement(item.logementId);
    }
  }

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1100;
    final isTablet = screenWidth >= 760;
    final hasNoData = _isLoading && _dashboardData == null;

    if (hasNoData) {
      return Scaffold(
        backgroundColor: _bgColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const AppSpacingInsets.all(28),
            child: _buildDashboardLoadingSkeleton(isDesktop: isDesktop),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Stack(
          children: [
            Row(
              children: [
                _Sidebar(
                  selectedIndex: _selectedSidebarIndex,
                  isSuperAdmin: isSuperAdmin,
                  onSelect: (index) {
                    setState(() => _selectedSidebarIndex = index);
                  },
                  onBack: () {
                    _logoutAdmin();
                  },
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const AppSpacingInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(isDesktop: isDesktop),
                        const SizedBox(height: 22),
                        if (_errorMessage != null) ...[
                          buildAdminInlineError(_errorMessage!),
                          const SizedBox(height: 22),
                        ],
                        if (_errorMessage == null &&
                            _selectedSidebarIndex == 0 &&
                            _isAnalyticsEmpty()) ...[
                          _EmptyBlock(
                            text: 'No data available yet',
                            icon: Icons.dashboard_outlined,
                            actionLabel: 'Reload',
                            onAction: () => _loadDashboard(),
                          ),
                        ] else
                          ..._buildSelectedContent(
                            isDesktop: isDesktop,
                            isTablet: isTablet,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_isActionInProgress)
              Positioned.fill(
                child: Container(
                  color: AppColors.hex22000000,
                  child: const Center(child: CircularProgressIndicator()),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _isAnalyticsEmpty() {
    final d = dashboardData;
    final hasKpis =
        d.totalProperties > 0 ||
        d.totalApproved > 0 ||
        d.totalRejected > 0 ||
        d.totalStudents > 0 ||
        d.pendingItems > 0;
    final hasChartActivity =
        d.evolution.usersDaily.any((v) => v > 0) ||
        d.evolution.logementsDaily.any((v) => v > 0) ||
        d.evolution.approvedDaily.any((v) => v > 0) ||
        d.evolution.rejectedDaily.any((v) => v > 0);
    return !hasKpis && !hasChartActivity;
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildDashboardLoadingSkeleton({required bool isDesktop}) {
    final card = Expanded(
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(18),
          border: Border.all(color: AppColors.hexFFE8EDF7),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: isDesktop ? 340 : double.infinity,
          height: 72,
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.circular(18),
            border: Border.all(color: AppColors.hexFFE8EDF7),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            card,
            const SizedBox(width: 14),
            card,
            const SizedBox(width: 14),
            card,
          ],
        ),
        const SizedBox(height: 16),
        _buildChartSkeleton(),
        const SizedBox(height: 16),
        _buildChartSkeleton(),
        const SizedBox(height: 16),
        Row(
          children: [
            card,
            const SizedBox(width: 14),
            card,
            const SizedBox(width: 14),
            card,
          ],
        ),
      ],
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildHeader({required bool isDesktop}) {
    final title = switch (_selectedSidebarIndex) {
      1 => 'Gestion des logements',
      2 => 'Activite des administrateurs',
      3 => 'Gestion des administrateurs',
      4 => 'Paiements',
      _ => 'Tableau de bord',
    };
    final subtitle = switch (_selectedSidebarIndex) {
      1 => 'Consultez les logements recents et le suivi des proprietaires',
      2 => 'Suivez l activite admin et les validations',
      3 =>
        isSuperAdmin
            ? 'Ajoutez, modifiez et activez/desactivez les comptes admins'
            : 'Meme interface admin, limitee a votre zone',
      4 => 'Suivez les paiements des publications logement',
      _ =>
        isSuperAdmin
            ? 'Bienvenue dans votre espace super administrateur'
            : 'Bienvenue dans votre espace administrateur de zone',
    };

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.symmetric(horizontal: 26, vertical: 24),
      decoration: BoxDecoration(
        borderRadius: AppRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [AppColors.hexFF2D67E8, AppColors.hexFF4584F4],
        ),
        boxShadow: [
          AppShadows.custom(
            color: _primaryColor.withValues(alpha: 0.18),
            blurRadius: 30,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: isDesktop
          ? Row(
              children: [
                Expanded(
                  child: _buildHeaderTitles(title: title, subtitle: subtitle),
                ),
                const SizedBox(width: 20),
                _buildHeaderActions(compact: false),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeaderTitles(title: title, subtitle: subtitle),
                const SizedBox(height: 18),
                _buildHeaderActions(compact: true),
              ],
            ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildHeaderTitles({required String title, required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const AppTextStyles.style(
            color: AppColors.white,
            fontSize: 32,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const AppTextStyles.style(
            color: AppColors.hexFFD9E6FF,
            fontSize: 18,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (_selectedSidebarIndex == 0) ...[
          const SizedBox(height: 12),
          _buildPeriodFilters(),
          const SizedBox(height: 8),
          Text(
            _lastUpdateText(),
            style: const AppTextStyles.style(
              color: AppColors.hexFFD9E6FF,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  // Ouvre un ecran ou une fenetre de detail pour continuer l'action.
  Future<void> _openUsersManagement({String? role, String? status}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            UsersManagementPage(initialRole: role, initialStatus: status),
      ),
    );
  }

  // Ouvre un ecran ou une fenetre de detail pour continuer l'action.
  Future<void> _openLogementsManagement({String? moderationStatus}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            LogementsManagementPage(initialModerationStatus: moderationStatus),
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildPeriodFilters() {
    // Execute cette etape metier puis retourne le resultat attendu.
    Widget chip({required String label, required _DashboardPeriod period}) {
      final selected = _selectedPeriod == period;
      return InkWell(
        borderRadius: AppRadius.circular(999),
        onTap: () => _selectDashboardPeriod(period),
        child: Container(
          padding: const AppSpacingInsets.symmetric(
            horizontal: 12,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.white
                : AppColors.white.withValues(alpha: 0.18),
            borderRadius: AppRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AppColors.white
                  : AppColors.white.withValues(alpha: 0.24),
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.style(
              color: selected ? AppColors.primary : AppColors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    final customLabel = _customRange == null
        ? 'Custom'
        : '${_customRange!.start.day}/${_customRange!.start.month} - ${_customRange!.end.day}/${_customRange!.end.month}';

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip(label: 'Today', period: _DashboardPeriod.today),
        chip(label: '7 days', period: _DashboardPeriod.sevenDays),
        chip(label: '30 days', period: _DashboardPeriod.thirtyDays),
        chip(label: customLabel, period: _DashboardPeriod.custom),
      ],
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  List<Widget> _buildSelectedContent({
    required bool isDesktop,
    required bool isTablet,
  }) {
    switch (_selectedSidebarIndex) {
      case 1:
        return [
          _buildStatsRow(isDesktop: isDesktop, isTablet: isTablet),
          const SizedBox(height: 22),
          _buildLogementSection(isDesktop: isDesktop),
        ];
      case 2:
        return [_buildNotificationsSection(isDesktop: isDesktop)];
      case 3:
        return [_buildManagementSection(isDesktop: isDesktop)];
      case 4:
        return const [PaymentsManagementPage(embedded: true)];
      default:
        return [
          _buildAnalyticsHub(
            isDesktop: isDesktop,
            isTablet: isTablet,
            canManageAdmins: canManageAdmins,
          ),
        ];
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildAnalyticsHub({
    required bool isDesktop,
    required bool isTablet,
    required bool canManageAdmins,
  }) {
    final trendUsers = _chartPayload.usersSeries;
    final trendLogements = _chartPayload.logementsSeries;
    final dayLabels = _chartPayload.dayLabels;
    final dayTimestamps = _chartPayload.dayTimestamps;

    final chartSection = isDesktop
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: _buildLineChartSection(
                  usersSeries: trendUsers,
                  logementsSeries: trendLogements,
                  dayLabels: dayLabels,
                  dayTimestamps: dayTimestamps,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(child: _buildDonutSection()),
            ],
          )
        : Column(
            children: [
              _buildLineChartSection(
                usersSeries: trendUsers,
                logementsSeries: trendLogements,
                dayLabels: dayLabels,
                dayTimestamps: dayTimestamps,
              ),
              const SizedBox(height: 14),
              _buildDonutSection(),
            ],
          );

    final bottomSection = isDesktop
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: _buildRecentActivityCompact()),
              const SizedBox(width: 14),
              Expanded(child: _buildQuickActionsCompact(canManageAdmins)),
              const SizedBox(width: 14),
              Expanded(child: _buildInsightsCompact()),
            ],
          )
        : Column(
            children: [
              _buildRecentActivityCompact(),
              const SizedBox(height: 14),
              _buildQuickActionsCompact(canManageAdmins),
              const SizedBox(height: 14),
              _buildInsightsCompact(),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatsRow(isDesktop: isDesktop, isTablet: isTablet),
        const SizedBox(height: 16),
        const Divider(height: 1, color: AppColors.hexFFE7ECF5),
        const SizedBox(height: 16),
        _buildPerformanceMetrics(),
        const SizedBox(height: 16),
        const Divider(height: 1, color: AppColors.hexFFE7ECF5),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: _deferCharts ? chartSection : _buildChartSkeleton(),
        ),
        const SizedBox(height: 16),
        _buildEvolutionSection(),
        const SizedBox(height: 16),
        _buildActionRequiredAndInsightRow(isDesktop: isDesktop),
        const SizedBox(height: 16),
        bottomSection,
      ],
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildChartSkeleton() {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.hexFFE8EDF7),
      ),
      child: SizedBox(
        height: 220,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 10,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.hexFFF1F5F9,
                borderRadius: AppRadius.circular(999),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              height: 10,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.hexFFF1F5F9,
                borderRadius: AppRadius.circular(999),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              height: 10,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.hexFFF1F5F9,
                borderRadius: AppRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildHeaderActions({required bool compact}) {
    final searchBox = Container(
      width: compact ? double.infinity : 330,
      height: 60,
      padding: const AppSpacingInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.16),
        borderRadius: AppRadius.circular(22),
      ),
      child: Row(
        children: [
          const SizedBox(width: 10),
          const Icon(Icons.search_rounded, color: AppColors.white70, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _headerSearchController,
              onChanged: (value) {
                if (!mounted) return;
                setState(() => _headerSearchQuery = value);
              },
              onSubmitted: (value) {
                final query = value.trim();
                if (query.isNotEmpty && canViewAuditLogs) {
                  _openAuditLogs(search: query);
                }
              },
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Rechercher...',
                hintStyle: const AppTextStyles.style(
                  color: AppColors.hexFF9CA3AF,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                filled: true,
                fillColor: AppColors.white,
                contentPadding: const AppSpacingInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: AppRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadius.circular(18),
                  borderSide: const BorderSide(color: AppColors.hexFFBFD0FF),
                ),
              ),
              style: const AppTextStyles.style(
                color: AppColors.hexFF1E293B,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    final roleLabel = isSuperAdmin ? 'Super Admin' : 'Admin';
    final zoneLabel = accessProfile.adminZone == null
        ? 'Toutes zones'
        : 'Zone ${accessProfile.adminZone}';
    final profileChip = Container(
      height: 60,
      padding: const AppSpacingInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.16),
        borderRadius: AppRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.white,
            child: Icon(
              Icons.admin_panel_settings_rounded,
              color: AppColors.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                roleLabel,
                style: const AppTextStyles.style(
                  color: AppColors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                zoneLabel,
                style: const AppTextStyles.style(
                  color: AppColors.hexFFD9E6FF,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (compact) {
      return Column(
        children: [
          searchBox,
          const SizedBox(height: 14),
          Align(alignment: Alignment.centerRight, child: profileChip),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [searchBox, const SizedBox(width: 14), profileChip],
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.//les KPIs en haut du dashboard
  Widget _buildStatsRow({required bool isDesktop, required bool isTablet}) {
    //les cadres chiffres en haut du dashboard
    final trends = dashboardData.kpiTrends;
    final usersValue = totalStudents + ownerOffers;
    final rejectedComparisonColor = trends.rejectedDeltaWeek == 0
        ? AppColors.hexFF64748B
        : AppColors.hexFFB91C1C;
    final cards = [
      _DashboardStatData(
        icon: Icons.groups_rounded,
        value: '$usersValue',
        label: 'Active Users',
        onTap: () => _openUsersManagement(),
        trendText: _weeklyTrendText(trends.usersDeltaWeek),
        trendIcon: _trendIcon(trends.usersDeltaWeek, inverse: false),
        trendChipColor: _trendColor(trends.usersDeltaWeek, inverse: false),
        comparisonText: _vsLastWeekText(
          currentValue: usersValue,
          deltaValue: trends.usersDeltaWeek,
        ),
        comparisonColor: _compareColor(
          usersValue,
          trends.usersDeltaWeek,
          inverse: false,
        ),
      ),
      _DashboardStatData(
        icon: Icons.school_rounded,
        value: '$totalStudents',
        label: 'Students',
        onTap: () => _openUsersManagement(role: 'student'),
        trendText: _weeklyTrendText(trends.studentsDeltaWeek),
        trendIcon: _trendIcon(trends.studentsDeltaWeek, inverse: false),
        trendChipColor: _trendColor(trends.studentsDeltaWeek, inverse: false),
        comparisonText: _vsLastWeekText(
          currentValue: totalStudents,
          deltaValue: trends.studentsDeltaWeek,
        ),
        comparisonColor: _compareColor(
          totalStudents,
          trends.studentsDeltaWeek,
          inverse: false,
        ),
      ),
      _DashboardStatData(
        icon: Icons.home_rounded,
        value: '$totalProperties',
        label: 'Logements',
        onTap: () => _openLogementsManagement(),
        trendText: _weeklyTrendText(trends.propsDeltaWeek),
        trendIcon: _trendIcon(trends.propsDeltaWeek, inverse: false),
        trendChipColor: _trendColor(trends.propsDeltaWeek, inverse: false),
        comparisonText: _vsLastWeekText(
          currentValue: totalProperties,
          deltaValue: trends.propsDeltaWeek,
        ),
        comparisonColor: _compareColor(
          totalProperties,
          trends.propsDeltaWeek,
          inverse: false,
        ),
      ),
      _DashboardStatData(
        icon: Icons.more_horiz_rounded,
        value: '$pendingItems',
        label: 'Pending',
        onTap: () => _openLogementsManagement(moderationStatus: 'pending'),
        trendText: _dailyTrendText(trends.pendingDeltaToday),
        trendIcon: _trendIcon(trends.pendingDeltaToday, inverse: true),
        trendChipColor: pendingItems > 0
            ? AppColors.hexFFFFD18B
            : AppColors.hexFFC7EBD2,
        comparisonText: _vsLastWeekText(
          currentValue: pendingItems,
          deltaValue: trends.pendingDeltaToday,
          suffix: 'vs hier',
        ),
        comparisonColor: _compareColor(
          pendingItems,
          trends.pendingDeltaToday,
          inverse: true,
        ),
      ),
      _DashboardStatData(
        icon: Icons.check_circle_rounded,
        value: '$totalApproved',
        label: 'Approved',
        onTap: () => _openLogementsManagement(moderationStatus: 'approved'),
        trendText: _weeklyTrendText(trends.approvedDeltaWeek),
        trendIcon: _trendIcon(trends.approvedDeltaWeek, inverse: false),
        trendChipColor: _trendColor(trends.approvedDeltaWeek, inverse: false),
        comparisonText: _vsLastWeekText(
          currentValue: totalApproved,
          deltaValue: trends.approvedDeltaWeek,
        ),
        comparisonColor: _compareColor(
          totalApproved,
          trends.approvedDeltaWeek,
          inverse: false,
        ),
      ),
      _DashboardStatData(
        icon: Icons.cancel_rounded,
        value: '$totalRejected',
        label: 'Rejected',
        onTap: () => _openLogementsManagement(moderationStatus: 'rejected'),
        trendText: _weeklyTrendText(trends.rejectedDeltaWeek),
        trendIcon: _trendIcon(trends.rejectedDeltaWeek, inverse: true),
        trendChipColor: AppColors.hexFFFDA4AF,
        comparisonText: _vsLastWeekText(
          currentValue: totalRejected,
          deltaValue: trends.rejectedDeltaWeek,
        ),
        comparisonColor: rejectedComparisonColor,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        int crossAxisCount;
        if (width >= 1680) {
          crossAxisCount = 6;
        } else if (width >= 1024) {
          crossAxisCount = 3;
        } else if (width >= 620) {
          crossAxisCount = 2;
        } else {
          crossAxisCount = 1;
        }

        final childAspectRatio = width >= 1024
            ? 2.15
            : (width >= 620 ? 2.5 : 2.75);

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            childAspectRatio: childAspectRatio,
          ),
          itemCount: cards.length,
          itemBuilder: (context, index) => _WebStatCard(data: cards[index]),
        );
      },
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildPerformanceMetrics() {
    final approval = _approvalRatePercent;
    final rejection = _rejectionRatePercent;
    final newUsers = dashboardData.evolution.usersWeekCount;
    final newLogements = dashboardData.evolution.logementsAddedWeek;

    final cards = [
      _PerfMetric(
        label: 'Approval Rate',
        value: '$approval%',
        color: AppColors.hexFF16A34A,
        icon: Icons.verified_rounded,
      ),
      _PerfMetric(
        label: 'Rejection Rate',
        value: '$rejection%',
        color: AppColors.hexFFDC2626,
        icon: Icons.report_gmailerrorred_rounded,
      ),
      _PerfMetric(
        label: 'New Users (7j)',
        value: '$newUsers',
        color: AppColors.hexFF2563EB,
        icon: Icons.person_add_alt_1_rounded,
      ),
      _PerfMetric(
        label: 'New Logements (7j)',
        value: '$newLogements',
        color: AppColors.hexFF0EA5E9,
        icon: Icons.add_home_work_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cardWidth = width >= 1200
            ? (width - 36) / 4
            : width >= 760
            ? (width - 24) / 3
            : width >= 520
            ? (width - 12) / 2
            : width;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: cards
              .map(
                (item) => SizedBox(
                  width: cardWidth.clamp(180.0, 360.0).toDouble(),
                  child: SizedBox(
                    height: 84,
                    child: _HoverMetricCard(item: item),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildLineChartSection({
    required List<double> usersSeries,
    required List<double> logementsSeries,
    required List<String> dayLabels,
    required List<String> dayTimestamps,
  }) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.hexFFE8EDF7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Users vs Properties (7 days)',
            style: AppTextStyles.style(
              color: AppColors.hexFF1E293B,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 220,
            child: RepaintBoundary(
              child: _SaaSLineChart(
                usersSeries: usersSeries,
                logementsSeries: logementsSeries,
                dayLabels: dayLabels,
                dayTimestamps: dayTimestamps,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _LegendChip(color: AppColors.hexFF2563EB, label: 'Users'),
              _LegendChip(color: AppColors.hexFF0EA5E9, label: 'Logements'),
            ],
          ),
        ],
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.split donuts pour taux approbation et rejet
  Widget _buildDonutSection() {
    final approved = totalApproved;
    final rejected = totalRejected;
    final total = approved + rejected;
    final approvedRate = total > 0 ? approved / total : 0.0;

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.hexFFE8EDF7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Validation split',
            style: AppTextStyles.style(
              color: AppColors.hexFF1E293B,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (total == 0)
            const SizedBox(
              height: 170,
              child: Center(
                child: Text(
                  'No activity yet',
                  style: AppTextStyles.style(
                    color: AppColors.hexFF64748B,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            Center(
              child: _SaaSDonutChart(
                approvedRate: approvedRate.clamp(0.0, 1.0),
                centerText: '$_approvalRatePercent% Approved',
              ),
            ),
          const SizedBox(height: 12),
          Text(
            'Approved: $approved  |  Rejected: $rejected',
            style: const AppTextStyles.style(
              color: AppColors.hexFF475569,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildRecentActivityCompact() {
    final list = recentActivities
        .where((item) => _matchesSearch([item.title, item.subtitle]))
        .take(4)
        .toList();
    final hasSearch = _normalizeSearch(_headerSearchQuery).isNotEmpty;
    return _DashboardPanel(
      title: 'Recent activity',
      actionLabel: canViewAuditLogs ? 'Voir tout' : '',
      onActionTap: canViewAuditLogs
          ? () => _openAuditLogs(search: _headerSearchQuery)
          : null,
      child: list.isEmpty
          ? _EmptyBlock(
              text: hasSearch
                  ? 'Aucun resultat pour "$_headerSearchQuery"'
                  : 'Aucune activite recente',
            )
          : Column(
              children: list
                  .map(
                    (item) => Padding(
                      padding: const AppSpacingInsets.only(bottom: 12),
                      child: _ActivityTile(item: item),
                    ),
                  )
                  .toList(),
            ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildQuickActionsCompact(bool canManageAdmins) {
    final actions = <_QuickActionItem>[
      _QuickActionItem(
        icon: Icons.home_rounded,
        label: 'Logements',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LogementsManagementPage()),
        ),
      ),
      _QuickActionItem(
        icon: Icons.people_rounded,
        label: 'Users',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => UsersManagementPage()),
        ),
      ),
      _QuickActionItem(
        icon: Icons.chat_rounded,
        label: 'Conversations',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ConversationsManagementPage()),
        ),
      ),
      if (canManageAdmins)
        _QuickActionItem(
          icon: Icons.admin_panel_settings_rounded,
          label: 'Admins',
          onTap: () => setState(() => _selectedSidebarIndex = 3),
        ),
    ];

    return _DashboardPanel(
      title: 'Quick actions',
      actionLabel: canManageAdmins ? 'Voir tout' : '',
      onActionTap: canManageAdmins
          ? () => setState(() => _selectedSidebarIndex = 3)
          : null,
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: actions
            .map(
              (item) => _CompactActionButton(
                icon: item.icon,
                label: item.label,
                onTap: item.onTap,
              ),
            )
            .toList(),
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildInsightsCompact() {
    return _DashboardPanel(
      title: 'Insights',
      actionLabel: canViewAuditLogs ? 'Details' : '',
      onActionTap: canViewAuditLogs
          ? () => _openAuditLogs(search: _headerSearchQuery)
          : null,
      child: _buildInsightsSection(),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.pour insights generes par le backend ou calcules localement
  List<_InsightViewModel> _resolvedInsights() {
    final backendInsights = dashboardData.smartInsights
        .map(
          (item) => _InsightViewModel(
            type: item.type.toLowerCase(),
            message: item.message,
            recommendation: item.recommendation,
          ),
        )
        .toList();

    if (backendInsights.isNotEmpty) {
      return backendInsights;
    }

    final insights = <_InsightViewModel>[];
    final pending = dashboardData.actionRequired.pendingLogements;
    final rejectionRate = _rejectionRatePercent;
    final usersGrowth = dashboardData.evolution.usersGrowthPercent;
    final approvedDelta = dashboardData.kpiTrends.approvedDeltaWeek;

    if (pending == 0) {
      insights.add(
        const _InsightViewModel(
          type: 'good',
          message: 'No pending approvals. System stable.',
        ),
      );
    }
    if (rejectionRate > 30) {
      insights.add(
        const _InsightViewModel(
          type: 'warning',
          message: 'High rejection rate detected.',
          recommendation: 'Review moderation criteria and listing quality.',
        ),
      );
    }
    if (usersGrowth > 50) {
      insights.add(
        const _InsightViewModel(
          type: 'good',
          message: 'Strong user growth this week.',
        ),
      );
    }
    if (approvedDelta > 0) {
      insights.add(
        const _InsightViewModel(
          type: 'good',
          message: 'Approval performance improved.',
        ),
      );
    }
    return insights;
  }

  Color _insightTypeColor(String type) {
    switch (type) {
      case 'critical':
        return AppColors.hexFFB91C1C;
      case 'warning':
        return AppColors.hexFFF59E0B;
      case 'good':
      default:
        return AppColors.hexFF15803D;
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildInsightsSection() {
    final insights = _resolvedInsights();

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(18),
        border: Border.all(color: AppColors.hexFFE8EDF7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Insights',
            style: AppTextStyles.style(
              color: AppColors.hexFF1E293B,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          if (insights.isEmpty)
            const _EmptyBlock(text: 'No data available yet')
          else
            ...insights
                .take(4)
                .map(
                  (insight) => Padding(
                    padding: const AppSpacingInsets.only(bottom: 8),
                    child: _InsightTile(insight: insight),
                  ),
                ),
        ],
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildEvolutionSection() {
    final evolution = dashboardData.evolution;
    final usersGrowth = evolution.usersGrowthPercent;
    final usersThisWeek = evolution.usersWeekCount;
    final usersLastWeek = evolution.usersPreviousWeekCount;
    final logementsWeek = evolution.logementsAddedWeek;
    final approvedWeek = evolution.approvedWeek;
    final rejectedWeek = evolution.rejectedWeek;
    final moderationTotal = (approvedWeek + rejectedWeek).clamp(1, 999999);
    final approvedRate = (approvedWeek / moderationTotal).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
        border: Border.all(color: AppColors.hexFFE8EDF7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Evolution',
            style: AppTextStyles.style(
              color: AppColors.hexFF1E293B,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _buildEvolutionRow(
            label: 'Utilisateurs',
            value: _trendDisplayText(
              current: usersThisWeek,
              previous: usersLastWeek,
              percent: usersGrowth,
              unit: 'users',
            ),
            progress: ((usersGrowth.abs()) / 100).clamp(0.0, 1.0),
            color: AppColors.hexFF2563EB,
            trendDelta: usersThisWeek - usersLastWeek,
          ),
          _buildEvolutionRow(
            label: 'Logements ajoutés',
            value: '$logementsWeek cette semaine',
            progress: (logementsWeek / 20).clamp(0.0, 1.0),
            color: AppColors.hexFF0EA5E9,
            trendDelta: dashboardData.kpiTrends.propsDeltaWeek,
          ),
          _buildEvolutionRow(
            label: 'Validation (approuvés/rejetés)',
            value: '$approvedWeek / $rejectedWeek',
            progress: approvedRate,
            color: AppColors.hexFF22C55E,
            trendDelta: approvedWeek - rejectedWeek,
          ),
        ],
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildEvolutionRow({
    required String label,
    required String value,
    required double progress,
    required Color color,
    required int trendDelta,
  }) {
    return Padding(
      padding: const AppSpacingInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const AppTextStyles.style(
                    color: AppColors.hexFF475569,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                value,
                style: const AppTextStyles.style(
                  color: AppColors.hexFF1E293B,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                trendDelta > 0
                    ? Icons.arrow_upward_rounded
                    : trendDelta < 0
                    ? Icons.arrow_downward_rounded
                    : Icons.horizontal_rule_rounded,
                size: 15,
                color: trendDelta > 0
                    ? AppColors.hexFF15803D
                    : trendDelta < 0
                    ? AppColors.hexFFB91C1C
                    : AppColors.hexFF64748B,
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: AppRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: progress,
              backgroundColor: AppColors.hexFFE2E8F0,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _trendDisplayText({
    required int current,
    required int previous,
    required int percent,
    required String unit,
  }) {
    const lowBaseThreshold = 5;
    if (previous >= 0 && previous < lowBaseThreshold) {
      final verb = current >= previous ? 'Increase' : 'Change';
      return '$verb from $previous to $current $unit';
    }
    return '${percent >= 0 ? '+' : ''}$percent% cette semaine';
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildActionRequiredAndInsightRow({required bool isDesktop}) {
    final actionCard = _buildActionRequiredCard();
    final insightCard = _buildSmartInsightCard();
    final rejectionCard = _buildRejectionAnalysisCard();
    final zoneCard = _buildZoneStatsCard();

    if (!isDesktop) {
      return Column(
        children: [
          actionCard,
          const SizedBox(height: 12),
          insightCard,
          const SizedBox(height: 12),
          rejectionCard,
          const SizedBox(height: 12),
          zoneCard,
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = ((constraints.maxWidth - 24) / 2)
            .clamp(280.0, 520.0)
            .toDouble();
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(width: cardWidth, child: actionCard),
            SizedBox(width: cardWidth, child: insightCard),
            SizedBox(width: cardWidth, child: rejectionCard),
            SizedBox(width: cardWidth, child: zoneCard),
          ],
        );
      },
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildActionRequiredCard() {
    final data = dashboardData.actionRequired;
    final hasUrgent = data.pendingLogements > 0;
    return _buildAnalyticsMiniCard(
      title: 'Actions requises',
      body:
          '${data.pendingLogements} logements en attente de validation\nUrgent: ${data.urgentActions}',
      icon: Icons.warning_amber_rounded,
      color: hasUrgent ? AppColors.hexFFF59E0B : AppColors.hexFF16A34A,
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildSmartInsightCard() {
    final insights = _resolvedInsights();
    final insight = insights.isNotEmpty
        ? insights.first
        : const _InsightViewModel(
            type: 'good',
            message: 'No data available yet',
          );
    final color = _insightTypeColor(insight.type);
    final body =
        insight.recommendation == null || insight.recommendation!.trim().isEmpty
        ? insight.message
        : '${insight.message}\nRecommendation: ${insight.recommendation}';
    return _buildAnalyticsMiniCard(
      title: 'Insight',
      body: body,
      icon: Icons.lightbulb_rounded,
      color: color,
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildRejectionAnalysisCard() {
    final top = dashboardData.rejectionAnalysis.take(2).toList();
    final text = top.isEmpty
        ? 'Aucun rejet cette semaine.'
        : top
              .map((item) => '${item.percent}% refus: ${item.reason}')
              .join('\n');
    return _buildAnalyticsMiniCard(
      title: 'Analyse rejets',
      body: text,
      icon: Icons.analytics_outlined,
      color: AppColors.hexFFEF4444,
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildZoneStatsCard() {
    final entries = dashboardData.zoneStats;
    final text = entries.isEmpty
        ? 'Aucune donnée zone'
        : entries
              .map(
                (item) =>
                    'Zone ${item.zone}: ${item.activeLogements} actifs, ${item.pendingLogements} pending, ${item.rejectedLogements} rejetes',
              )
              .join('\n');
    return _buildAnalyticsMiniCard(
      title: 'Stats zones',
      body: text,
      icon: Icons.public_rounded,
      color: AppColors.hexFF0EA5E9,
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildAnalyticsMiniCard({
    required String title,
    required String body,
    required IconData icon,
    required Color color,
  }) {
    return _HoverLift(
      child: Container(
        width: double.infinity,
        padding: const AppSpacingInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(18),
          border: Border.all(color: AppColors.hexFFE8EDF7),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const AppTextStyles.style(
                    color: AppColors.hexFF1E293B,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: const AppTextStyles.style(
                color: AppColors.hexFF64748B,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildLogementSection({required bool isDesktop}) {
    final actions = Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _AddEntityButton(
          icon: Icons.add_home_work_rounded,
          label: 'Ajouter logement',
          onTap: _openAddLogement,
        ),
        _AddEntityButton(
          icon: Icons.add_business_rounded,
          label: 'Ajouter proprietaire',
          onTap: () => _showAddEntityDialog('Proprietaire'),
        ),
        _AddEntityButton(
          icon: Icons.refresh_rounded,
          label: 'Actualiser',
          onTap: () => _loadDashboard(showLoader: false),
        ),
      ],
    );

    final latestPanel = _DashboardPanel(
      title: 'Derniers logements',
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => LogementsManagementPage()),
      ),
      child: latestProperties.isEmpty
          ? const _EmptyBlock(text: 'Aucun logement disponible')
          : Column(
              children: latestProperties
                  .map(
                    (property) => Padding(
                      padding: const AppSpacingInsets.only(bottom: 18),
                      child: _ListingTile(property: property),
                    ),
                  )
                  .toList(),
            ),
    );

    final ownersPanel = _DashboardPanel(
      title: 'Suivi proprietaires',
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              LogementsManagementPage(initialModerationStatus: 'pending'),
        ),
      ),
      child: Column(
        children: [
          const _ManagementHeaderRow(
            columns: ['Proprietaire', 'Annonce', 'Statut', 'Action'],
          ),
          const SizedBox(height: 10),
          ...ownerManagementItems.map(
            (item) => Padding(
              padding: const AppSpacingInsets.only(bottom: 12),
              child: _OwnerManagementTile(
                item: item,
                onViewDetails: () => _openModerationSheet(item),
                onEdit: () => _editDashboardLogement(item),
                onApprove: () => _openModerationSheet(
                  item,
                  initialIntent: _ModerationIntent.approve,
                ),
                onReject: () => _openModerationSheet(
                  item,
                  initialIntent: _ModerationIntent.reject,
                ),
                onDelete: () => _deleteDashboardLogement(item),
              ),
            ),
          ),
        ],
      ),
    );

    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          actions,
          const SizedBox(height: 22),
          latestPanel,
          const SizedBox(height: 22),
          ownersPanel,
        ],
      );
    }

    if (isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          actions,
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: latestPanel),
              const SizedBox(width: 22),
              Expanded(child: ownersPanel),
            ],
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildNotificationsSection({required bool isDesktop}) {
    final filteredActivities = recentActivities
        .where((item) => _matchesSearch([item.title, item.subtitle]))
        .toList();
    final filteredNotifications = approvalNotifications
        .where((item) => _matchesSearch([item.title, item.subtitle]))
        .toList();
    final hasSearch = _normalizeSearch(_headerSearchQuery).isNotEmpty;

    final summaryCards = Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        _InfoChip(
          icon: Icons.notifications_active_rounded,
          label: 'Notifications',
          value: '${approvalNotifications.length}',
          color: AppColors.hexFFF59E0B,
        ),
        _InfoChip(
          icon: Icons.history_toggle_off_rounded,
          label: 'Activites',
          value: '${recentActivities.length}',
          color: _primaryColor,
        ),
      ],
    );

    final activityPanel = _DashboardPanel(
      title: 'Activite recente',
      actionLabel: canViewAuditLogs ? 'Voir tout' : '',
      onActionTap: canViewAuditLogs
          ? () => _openAuditLogs(search: _headerSearchQuery)
          : null,
      child: filteredActivities.isEmpty
          ? _EmptyBlock(
              text: hasSearch
                  ? 'Aucun resultat pour "$_headerSearchQuery"'
                  : 'Aucune activite recente',
            )
          : Column(
              children: filteredActivities
                  .map(
                    (item) => Padding(
                      padding: const AppSpacingInsets.only(bottom: 16),
                      child: _ActivityTile(item: item),
                    ),
                  )
                  .toList(),
            ),
    );

    final notificationPanel = _DashboardPanel(
      title: 'Notifications d\'approbation',
      actionLabel: 'Voir tout',
      onActionTap: () => _openApprovalNotificationTarget(
        filteredNotifications.isNotEmpty
            ? filteredNotifications.first.target
            : 'logement_update',
      ),
      child: filteredNotifications.isEmpty
          ? _EmptyBlock(
              text: hasSearch
                  ? 'Aucun resultat pour "$_headerSearchQuery"'
                  : 'Aucune notification',
            )
          : Column(
              children: filteredNotifications
                  .map(
                    (item) => Padding(
                      padding: const AppSpacingInsets.only(bottom: 16),
                      child: _NotificationTile(
                        item: item,
                        onTap: () =>
                            _openApprovalNotificationTarget(item.target),
                      ),
                    ),
                  )
                  .toList(),
            ),
    );

    if (!isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          summaryCards,
          const SizedBox(height: 22),
          activityPanel,
          const SizedBox(height: 22),
          notificationPanel,
        ],
      );
    }

    if (isDesktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          summaryCards,
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: activityPanel),
              const SizedBox(width: 22),
              Expanded(child: notificationPanel),
            ],
          ),
        ],
      );
    }

    return const SizedBox.shrink();
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildManagementGrid({required bool isDesktop}) {
    final users = filteredUserManagementItems;
    final owners = filteredOwnerManagementItems;

    final usersPanel = _DashboardPanel(
      title: 'Gestion des utilisateurs',
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => UsersManagementPage()),
      ),
      child: users.isEmpty
          ? const _EmptyBlock(
              text: 'Aucun utilisateur ne correspond aux filtres.',
            )
          : Column(
              children: [
                const _ManagementHeaderRow(
                  columns: ['Utilisateur', 'Role', 'Statut', 'Action'],
                ),
                const SizedBox(height: 10),
                ...users.map(
                  (item) => Padding(
                    padding: const AppSpacingInsets.only(bottom: 12),
                    child: _UserManagementTile(
                      item: item,
                      onEdit: () => _editDashboardUser(item),
                      onDelete: () => _deleteDashboardUser(item),
                    ),
                  ),
                ),
              ],
            ),
    );

    final ownersPanel = _DashboardPanel(
      title: 'Gestion des propriétaires',
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => LogementsManagementPage()),
      ),
      child: owners.isEmpty
          ? _EmptyBlock(
              text: 'Aucun propriétaire ne correspond aux filtres actuels.',
              icon: Icons.apartment_rounded,
              actionLabel: 'Reinitialiser les filtres',
              onAction: _resetFilters,
            )
          : Column(
              children: [
                const _ManagementHeaderRow(
                  columns: ['Proprietaire', 'Annonce', 'Statut', 'Action'],
                ),
                const SizedBox(height: 10),
                ...owners.map(
                  (item) => Padding(
                    padding: const AppSpacingInsets.only(bottom: 12),
                    child: _OwnerManagementTile(
                      item: item,
                      onViewDetails: () => _openModerationSheet(item),
                      onEdit: () => _editDashboardLogement(item),
                      onApprove: () => _openModerationSheet(
                        item,
                        initialIntent: _ModerationIntent.approve,
                      ),
                      onReject: () => _openModerationSheet(
                        item,
                        initialIntent: _ModerationIntent.reject,
                      ),
                      onDelete: () => _deleteDashboardLogement(item),
                    ),
                  ),
                ),
              ],
            ),
    );

    final studentsPanel = _DashboardPanel(
      title: 'Gestion des étudiants',
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ColocationRequestsPage()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const AppSpacingInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.hexFFF8FAFE,
              borderRadius: AppRadius.circular(14),
              border: Border.all(color: AppColors.hexFFE2E8F0),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.hexFFEAF0FF,
                    borderRadius: AppRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.groups_rounded,
                    color: AppColors.hexFF2563EB,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Publications colocation etudiants a moderer',
                    style: const AppTextStyles.style(
                      color: AppColors.hexFF334155,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _StatusBadge(
                text: '$pendingItems en attente',
                color: AppColors.hexFFF59E0B,
              ),
              _StatusBadge(
                text: '$totalStudents etudiants',
                color: AppColors.hexFF2563EB,
              ),
              _StatusBadge(
                text: '$totalApproved approuvees',
                color: AppColors.hexFF16A34A,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ColocationRequestsPage()),
                  ),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Ouvrir la moderation'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () =>
                      _openLogementsManagement(moderationStatus: 'pending'),
                  icon: const Icon(Icons.pending_actions_rounded, size: 18),
                  label: const Text('Voir en attente'),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (isDesktop) {
      return Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: usersPanel),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  children: [
                    ownersPanel,
                    const SizedBox(height: 22),
                    studentsPanel,
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        usersPanel,
        const SizedBox(height: 22),
        ownersPanel,
        const SizedBox(height: 22),
        studentsPanel,
      ],
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildManagementSection({required bool isDesktop}) {
    final actionCards = isDesktop
        ? Row(
            children: [
              Expanded(
                child: _ManagementActionCard(
                  icon: Icons.person_add_alt_1_rounded,
                  title: 'Ajouter un etudiant',
                  subtitle:
                      'Creer un compte etudiant avec email, mot de passe et numero.',
                  buttonLabel: 'Nouvel etudiant',
                  onTap: () => _showAddEntityDialog('Etudiant'),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: _ManagementActionCard(
                  icon: Icons.add_business_rounded,
                  title: 'Ajouter un proprietaire',
                  subtitle:
                      'Creer un compte owner reserve a la gestion administrateur.',
                  buttonLabel: 'Nouveau proprietaire',
                  onTap: () => _showAddEntityDialog('Proprietaire'),
                ),
              ),
            ],
          )
        : Column(
            children: [
              _ManagementActionCard(
                icon: Icons.person_add_alt_1_rounded,
                title: 'Ajouter un etudiant',
                subtitle:
                    'Creer un compte etudiant avec email, mot de passe et numero.',
                buttonLabel: 'Nouvel etudiant',
                onTap: () => _showAddEntityDialog('Etudiant'),
              ),
              const SizedBox(height: 18),
              _ManagementActionCard(
                icon: Icons.add_business_rounded,
                title: 'Ajouter un proprietaire',
                subtitle:
                    'Creer un compte owner reserve a la gestion administrateur.',
                buttonLabel: 'Nouveau proprietaire',
                onTap: () => _showAddEntityDialog('Proprietaire'),
              ),
            ],
          );

    final managementButtons = [
      _ManagementQuickButton(
        icon: Icons.people_rounded,
        label: 'Utilisateurs',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => UsersManagementPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.home_rounded,
        label: 'Logements',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LogementsManagementPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.star_rounded,
        label: 'Avis',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ReviewsManagementPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.group_rounded,
        label: 'Colocations',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ColocationRequestsPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.chat_rounded,
        label: 'Conversations',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ConversationsManagementPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.policy_rounded,
        label: 'Audit Logs',
        onTap: () => _openAuditLogs(),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _AddEntityButton(
              icon: Icons.admin_panel_settings_rounded,
              label: 'Ajouter admin',
              onTap: canManageAdmins
                  ? _showAddAdminDialog
                  : () => showAdminError(
                      context,
                      'Action reservee au super administrateur',
                    ),
            ),
            _AddEntityButton(
              icon: Icons.person_add_alt_1_rounded,
              label: 'Ajouter etudiant',
              onTap: () => _showAddEntityDialog('Etudiant'),
            ),
            _AddEntityButton(
              icon: Icons.add_business_rounded,
              label: 'Ajouter proprietaire',
              onTap: () => _showAddEntityDialog('Proprietaire'),
            ),
            _AddEntityButton(
              icon: Icons.refresh_rounded,
              label: 'Actualiser',
              onTap: () => _loadDashboard(showLoader: false),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _buildManagementFilters(),
        const SizedBox(height: 14),
        actionCards,
        const SizedBox(height: 22),
        _DashboardPanel(
          title: 'Acces rapide - Gestion',
          actionLabel: 'Voir tous',
          onActionTap: () => setState(() => _selectedSidebarIndex = 3),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isDesktop
                  ? 3
                  : (MediaQuery.of(context).size.width > 600 ? 2 : 1),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.3,
            ),
            itemCount: managementButtons.length,
            itemBuilder: (ctx, idx) => managementButtons[idx],
          ),
        ),
        const SizedBox(height: 22),
        _buildManagementGrid(isDesktop: isDesktop),
      ],
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _buildManagementFilters() {
    final zoneOptions = <String>{
      if ((accessProfile.adminZone ?? '').trim().isNotEmpty)
        accessProfile.adminZone!.trim(),
      'nord',
      'centre',
      'sud',
    };

    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(18),
        border: Border.all(color: AppColors.hexFFE8EDF7),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<String>(
              initialValue: _managementRoleFilter,
              decoration: const InputDecoration(labelText: 'Role'),
              items: const [
                DropdownMenuItem(value: '', child: Text('Tous roles')),
                DropdownMenuItem(value: 'admin', child: Text('Admin')),
                DropdownMenuItem(
                  value: 'super_admin',
                  child: Text('Super Admin'),
                ),
                DropdownMenuItem(value: 'owner', child: Text('Proprietaire')),
                DropdownMenuItem(value: 'student', child: Text('Etudiant')),
              ],
              onChanged: (value) {
                setState(() => _managementRoleFilter = value ?? '');
              },
            ),
          ),
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<String>(
              initialValue: _managementStatusFilter,
              decoration: const InputDecoration(labelText: 'Statut'),
              items: const [
                DropdownMenuItem(value: '', child: Text('Tous statuts')),
                DropdownMenuItem(value: 'actif', child: Text('Actif')),
                DropdownMenuItem(value: 'inactif', child: Text('Inactif')),
                DropdownMenuItem(value: 'bloque', child: Text('Bloque')),
                DropdownMenuItem(value: 'approuve', child: Text('Approuve')),
                DropdownMenuItem(
                  value: 'en attente',
                  child: Text('En attente'),
                ),
                DropdownMenuItem(value: 'rejete', child: Text('Rejete')),
              ],
              onChanged: (value) {
                setState(() => _managementStatusFilter = value ?? '');
              },
            ),
          ),
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<String>(
              initialValue: _managementZoneFilter,
              decoration: const InputDecoration(labelText: 'Zone'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Toutes zones')),
                ...zoneOptions.map(
                  (zone) => DropdownMenuItem(
                    value: zone,
                    child: Text(zone[0].toUpperCase() + zone.substring(1)),
                  ),
                ),
              ],
              onChanged: (value) {
                setState(() => _managementZoneFilter = value ?? '');
              },
            ),
          ),
          TextButton.icon(
            onPressed: () {
              setState(() {
                _managementRoleFilter = '';
                _managementStatusFilter = '';
                _managementZoneFilter = '';
              });
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reset filtres'),
          ),
        ],
      ),
    );
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<void> _showAddEntityDialog(String entityType) async {
    final formKey = GlobalKey<FormState>();
    final nomCtrl = TextEditingController();
    final prenomCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final numeroCtrl = TextEditingController();
    final agenceCtrl = TextEditingController();
    final adresseCtrl = TextEditingController();
    final isOwner = entityType == 'Proprietaire';

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const AppSpacingInsets.symmetric(
            horizontal: 16,
            vertical: 20,
          ),
          backgroundColor: AppColors.transparent,
          child: Container(
            width: 460,
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 620),
            padding: const AppSpacingInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.circular(28),
              boxShadow: [
                AppShadows.custom(
                  color: AppColors.black.withValues(alpha: 0.08),
                  blurRadius: 30,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: _primaryColor.withValues(alpha: 0.10),
                            borderRadius: AppRadius.circular(14),
                          ),
                          child: Icon(
                            entityType == 'Etudiant'
                                ? Icons.person_add_alt_1_rounded
                                : Icons.add_business_rounded,
                            color: _primaryColor,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ajouter $entityType',
                                style: const AppTextStyles.style(
                                  color: _textDark,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isOwner
                                    ? 'Creez un compte proprietaire depuis l espace admin'
                                    : 'Creez un compte etudiant avec les informations essentielles',
                                style: const AppTextStyles.style(
                                  color: _textGrey,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: _textGrey,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _AdminFormField(
                      controller: nomCtrl,
                      label: isOwner ? 'Nom du proprietaire' : 'Nom',
                      icon: Icons.badge_outlined,
                    ),
                    const SizedBox(height: 14),
                    _AdminFormField(
                      controller: prenomCtrl,
                      label: isOwner ? 'Prenom du proprietaire' : 'Prenom',
                      icon: Icons.person_outline_rounded,
                    ),
                    if (isOwner) ...[
                      const SizedBox(height: 14),
                      _AdminFormField(
                        controller: agenceCtrl,
                        label: 'Agence ou raison sociale',
                        icon: Icons.apartment_rounded,
                        validator: (value) => null,
                      ),
                    ],
                    const SizedBox(height: 14),
                    _AdminFormField(
                      controller: emailCtrl,
                      label: 'Email',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        final email = (value ?? '').trim();
                        if (email.isEmpty) return 'Email obligatoire';
                        final isValid = RegExp(
                          r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$',
                        ).hasMatch(email);
                        if (!isValid) return 'Email invalide';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    _AdminFormField(
                      controller: passwordCtrl,
                      label: 'Mot de passe',
                      icon: Icons.lock_outline_rounded,
                      obscureText: true,
                      validator: (value) {
                        final password = (value ?? '').trim();
                        if (password.isEmpty) {
                          return 'Mot de passe obligatoire';
                        }
                        if (!PasswordPolicy.isValid(password)) {
                          return PasswordPolicy.errorMessage;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    _AdminFormField(
                      controller: numeroCtrl,
                      label: isOwner ? 'Telephone' : 'Numero',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: (value) {
                        final phone = (value ?? '').trim();
                        if (phone.isEmpty) return 'Numero obligatoire';
                        return null;
                      },
                    ),
                    if (isOwner) ...[
                      const SizedBox(height: 14),
                      _AdminFormField(
                        controller: adresseCtrl,
                        label: 'Adresse',
                        icon: Icons.location_on_outlined,
                        validator: (value) => null,
                      ),
                    ],
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;

                          Navigator.pop(dialogContext);

                          setState(() => _isActionInProgress = true);
                          try {
                            if (entityType == 'Etudiant') {
                              await widget._createStudentUseCase(
                                nom: nomCtrl.text,
                                prenom: prenomCtrl.text,
                                email: emailCtrl.text,
                                password: passwordCtrl.text,
                                phone: numeroCtrl.text,
                              );
                            } else {
                              await widget._createOwnerUseCase(
                                nom: nomCtrl.text,
                                prenom: prenomCtrl.text,
                                email: emailCtrl.text,
                                password: passwordCtrl.text,
                                phone: numeroCtrl.text,
                                agencyName: agenceCtrl.text,
                                address: adresseCtrl.text,
                                ownerZone: accessProfile.adminZone,
                              );
                            }

                            await _loadDashboard(showLoader: false);
                            if (!mounted) return;
                            showAdminSuccess(
                              context,
                              'Compte cree avec succes',
                            );
                          } catch (error) {
                            if (!mounted) return;
                            showAdminError(
                              context,
                              error.toString().replaceFirst('Exception: ', ''),
                            );
                          } finally {
                            if (mounted) {
                              setState(() => _isActionInProgress = false);
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryColor,
                          foregroundColor: AppColors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Ajouter',
                          style: AppTextStyles.style(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<void> _showAddAdminDialog() async {
    if (!_ensureCanManageAdmins()) return;

    final formKey = GlobalKey<FormState>();
    final usernameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String zone = 'nord';
    bool active = true;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Ajouter un admin'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: usernameCtrl,
                    decoration: const InputDecoration(labelText: 'Nom'),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty ? 'Nom obligatoire' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (value) {
                      final email = (value ?? '').trim();
                      if (email.isEmpty) return 'Email obligatoire';
                      final ok = RegExp(
                        r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$',
                      ).hasMatch(email);
                      return ok ? null : 'Email invalide';
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: passwordCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe',
                    ),
                    obscureText: true,
                    validator: (value) {
                      final password = (value ?? '').trim();
                      if (password.isEmpty) return 'Mot de passe obligatoire';
                      if (!PasswordPolicy.isValid(password)) {
                        return PasswordPolicy.errorMessage;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  StatefulBuilder(
                    builder: (context, setModalState) {
                      return DropdownButtonFormField<String>(
                        initialValue: zone,
                        decoration: const InputDecoration(labelText: 'Zone'),
                        items: const [
                          DropdownMenuItem(value: 'nord', child: Text('Nord')),
                          DropdownMenuItem(
                            value: 'centre',
                            child: Text('Centre'),
                          ),
                          DropdownMenuItem(value: 'sud', child: Text('Sud')),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setModalState(() => zone = value);
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  StatefulBuilder(
                    builder: (context, setModalState) {
                      return SwitchListTile.adaptive(
                        contentPadding: AppSpacingInsets.zero,
                        title: const Text('Actif'),
                        value: active,
                        onChanged: (value) =>
                            setModalState(() => active = value),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.pop(dialogContext);
                setState(() => _isActionInProgress = true);
                try {
                  await widget._createAdminUseCase(
                    username: usernameCtrl.text,
                    email: emailCtrl.text,
                    password: passwordCtrl.text,
                    zone: zone,
                    active: active,
                  );
                  await _loadDashboard(showLoader: false);
                  if (!mounted) return;
                  showAdminSuccess(context, 'Admin ajoute avec succes');
                } catch (error) {
                  if (!mounted) return;
                  showAdminError(
                    context,
                    error.toString().replaceFirst('Exception: ', ''),
                  );
                } finally {
                  if (mounted) {
                    setState(() => _isActionInProgress = false);
                  }
                }
              },
              child: const Text('Ajouter'),
            ),
          ],
        );
      },
    );
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur (edition d'un admin).
  Future<void> _editDashboardUser(_UserManagementItem item) async {
    if (item.userId <= 0) {
      return;
    }
    if (!_ensureCanManageAdmins()) return;

    final usernameCtrl = TextEditingController(text: item.name);
    final emailCtrl = TextEditingController(text: item.email);
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Modifier utilisateur'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: usernameCtrl,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Nom requis' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Email requis' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              Navigator.pop(dialogCtx, true);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isActionInProgress = true);
    try {
      await widget._updateUserUseCase(item.userId, {
        'username': usernameCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
      });
      await _loadDashboard(showLoader: false);
      if (!mounted) return;
      showAdminSuccess(context, 'Utilisateur modifie avec succes');
    } catch (error) {
      if (!mounted) return;
      showAdminError(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  // Supprime l'element cible apres verification, puis rafraichit les donnees.
  Future<void> _deleteDashboardUser(_UserManagementItem item) async {
    if (item.userId <= 0) {
      return;
    }
    if (!_ensureCanManageAdmins()) return;

    final reasons = const [
      'Violation des règles SmartStay',
      'Activité suspecte détectée',
      'Informations du compte non conformes',
      'Non-respect des conditions d’utilisation',
      'Demande de l’utilisateur',
      'Autre',
    ];
    String selectedReason = reasons.first;
    final customReasonCtrl = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Supprimer utilisateur'),
        content: SizedBox(
          width: 460,
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Supprimer ${item.name} ? Le motif sera envoyé par email SMTP.',
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedReason,
                    decoration: const InputDecoration(
                      labelText: 'Motif',
                      border: OutlineInputBorder(),
                    ),
                    items: reasons
                        .map(
                          (reason) => DropdownMenuItem(
                            value: reason,
                            child: Text(reason),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setModalState(() => selectedReason = value);
                    },
                  ),
                  if (selectedReason == 'Autre') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customReasonCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Cause personnalisée',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              final resolved = selectedReason == 'Autre'
                  ? customReasonCtrl.text.trim()
                  : selectedReason;
              if (resolved.length < 6) {
                showAdminError(
                  context,
                  'Le motif doit contenir au moins 6 caractères',
                );
                return;
              }
              Navigator.pop(dialogCtx, resolved);
            },
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    customReasonCtrl.dispose();
    if (reason == null || !mounted) return;

    setState(() => _isActionInProgress = true);
    try {
      await widget._deleteUserUseCase(item.userId, reason: reason);
      await _loadDashboard(showLoader: false);
      if (!mounted) return;
      showAdminSuccess(context, 'Utilisateur supprime avec succes');
    } catch (error) {
      if (!mounted) return;
      showAdminError(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  // Supprime l'element cible apres verification, puis rafraichit les donnees.
  Future<void> _deleteDashboardLogement(_OwnerManagementItem item) async {
    if (item.logementId <= 0) {
      return;
    }
    if (!_ensureCanManageZoneResource()) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: const Text('Voulez-vous supprimer ce logement ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final reason = await showDeleteLogementReasonDialog(context);
    if (reason == null || reason.trim().isEmpty || !mounted) return;

    setState(() => _isActionInProgress = true);
    try {
      await widget._deleteLogementUseCase(item.logementId, reason: reason);
      await _loadDashboard(showLoader: false);
      if (!mounted) return;
      showAdminSuccess(context, 'Logement supprime avec succes');
    } catch (error) {
      if (!mounted) return;
      showAdminError(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<void> _editDashboardLogement(_OwnerManagementItem item) async {
    if (item.logementId <= 0) return;
    if (!_ensureCanManageZoneResource()) return;

    final property = item.property;
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController(text: item.propertyTitle);
    final cityCtrl = TextEditingController(text: item.city);
    final priceCtrl = TextEditingController(
      text: (property?.prix ?? 0).toStringAsFixed(0),
    );
    final descCtrl = TextEditingController(text: property?.description ?? '');
    String type = (property?.type ?? 'appartement').trim().toLowerCase();
    if (!['studio', 'appartement', 'colocation'].contains(type)) {
      type = 'appartement';
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Modifier logement'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Titre'),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty ? 'Titre requis' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'Ville'),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty ? 'Ville requise' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: priceCtrl,
                    decoration: const InputDecoration(labelText: 'Prix'),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      final text = (value ?? '').trim();
                      if (text.isEmpty) return 'Prix requis';
                      if (double.tryParse(text) == null) return 'Prix invalide';
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(value: 'studio', child: Text('Studio')),
                      DropdownMenuItem(
                        value: 'appartement',
                        child: Text('Appartement'),
                      ),
                      DropdownMenuItem(
                        value: 'colocation',
                        child: Text('Colocation'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setDialogState(() => type = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: descCtrl,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.pop(dialogCtx, true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isActionInProgress = true);
    try {
      await widget._updateLogementUseCase(item.logementId, {
        'title': titleCtrl.text.trim(),
        'city': cityCtrl.text.trim(),
        'price': double.parse(priceCtrl.text.trim()),
        'details': type,
        'description': descCtrl.text.trim(),
      });
      await _loadDashboard(showLoader: false);
      if (!mounted) return;
      showAdminSuccess(context, 'Logement modifie avec succes');
    } catch (error) {
      if (!mounted) return;
      showAdminError(context, error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isActionInProgress = false);
      }
    }
  }

  // Nettoie les controllers pour eviter les fuites memoire quand la page se ferme.
  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _lastUpdateTicker?.cancel();
    _headerSearchController.dispose();
    super.dispose();
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selectedIndex,
    required this.isSuperAdmin,
    required this.onSelect,
    required this.onBack,
  });

  final int selectedIndex;
  final bool isSuperAdmin;
  final ValueChanged<int> onSelect;
  final VoidCallback onBack;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      margin: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(28),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 18),
          _SidebarButton(
            icon: Icons.grid_view_rounded,
            label: 'Dashboard',
            selected: selectedIndex == 0,
            onTap: () => onSelect(0),
          ),
          const SizedBox(height: 24),
          _SidebarButton(
            icon: Icons.home_rounded,
            label: 'Logements',
            selected: selectedIndex == 1,
            onTap: () => onSelect(1),
          ),
          const SizedBox(height: 16),
          _SidebarButton(
            icon: Icons.notifications_rounded,
            label: 'Activite',
            selected: selectedIndex == 2,
            onTap: () => onSelect(2),
          ),
          const SizedBox(height: 16),
          _SidebarButton(
            icon: Icons.person_rounded,
            label: 'Admins',
            selected: selectedIndex == 3,
            onTap: () => onSelect(3),
          ),
          const SizedBox(height: 16),
          _SidebarButton(
            icon: Icons.payments_rounded,
            label: 'Paiements',
            selected: selectedIndex == 4,
            onTap: () => onSelect(4),
          ),
          const Spacer(),
          _SidebarButton(
            icon: Icons.logout_rounded,
            label: 'Logout',
            onTap: onBack,
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _SidebarButton extends StatefulWidget {
  const _SidebarButton({
    required this.icon,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  State<_SidebarButton> createState() => _SidebarButtonState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _SidebarButtonState extends State<_SidebarButton> {
  bool _hovered = false;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final active = widget.selected || _hovered;
    return Material(
      color: AppColors.transparent,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          borderRadius: AppRadius.circular(22),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            width: 56,
            padding: const AppSpacingInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: active ? AppColors.hexFFF0F4FF : AppColors.transparent,
              borderRadius: AppRadius.circular(22),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.icon,
                  color: active ? AppColors.primary : _sidebarIcon,
                  size: 26,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.style(
                    color: active ? AppColors.primary : _sidebarIcon,
                    fontSize: 10,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _DashboardStatData {
  const _DashboardStatData({
    required this.icon,
    required this.value,
    required this.label,
    required this.trendText,
    required this.trendIcon,
    required this.trendChipColor,
    required this.comparisonText,
    required this.comparisonColor,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final String trendText;
  final IconData trendIcon;
  final Color trendChipColor;
  final String comparisonText;
  final Color comparisonColor;
  final VoidCallback? onTap;

  bool get comparisonIsPositive => comparisonText.trim().startsWith('+');
  bool get comparisonIsNegative => comparisonText.trim().startsWith('-');
}

// Widget prive de support: factorise une partie de l'interface.
class _PerfMetric {
  const _PerfMetric({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
}

// Widget prive de support: factorise une partie de l'interface.
class _HoverMetricCard extends StatefulWidget {
  const _HoverMetricCard({required this.item});

  final _PerfMetric item;

  @override
  State<_HoverMetricCard> createState() => _HoverMetricCardState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _HoverMetricCardState extends State<_HoverMetricCard> {
  bool _hovered = false;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOut,
        padding: const AppSpacingInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.circular(16),
          border: Border.all(color: AppColors.hexFFE8EDF7),
          boxShadow: [
            AppShadows.custom(
              color: AppColors.hexFF1E293B.withValues(
                alpha: _hovered ? 0.08 : 0.03,
              ),
              blurRadius: _hovered ? 14 : 8,
              offset: Offset(0, _hovered ? 8 : 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: widget.item.color.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(widget.item.icon, size: 18, color: widget.item.color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const AppTextStyles.style(
                      color: AppColors.hexFF64748B,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.item.value,
                    style: AppTextStyles.style(
                      color: widget.item.color,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _InsightViewModel {
  const _InsightViewModel({
    required this.type,
    required this.message,
    this.recommendation,
  });

  final String type;
  final String message;
  final String? recommendation;
}

// Widget prive de support: factorise une partie de l'interface.
class _InsightTile extends StatelessWidget {
  const _InsightTile({required this.insight});

  final _InsightViewModel insight;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final normalizedType = insight.type.toLowerCase();
    final color = switch (normalizedType) {
      'critical' => AppColors.hexFFB91C1C,
      'warning' => AppColors.hexFFF59E0B,
      _ => AppColors.hexFF15803D,
    };
    final icon = switch (normalizedType) {
      'critical' => Icons.error_rounded,
      'warning' => Icons.warning_rounded,
      _ => Icons.check_circle_rounded,
    };
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: AppRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Text(
                normalizedType.toUpperCase(),
                style: AppTextStyles.style(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            insight.message,
            style: const AppTextStyles.style(
              color: AppColors.hexFF334155,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
          if (insight.recommendation != null &&
              insight.recommendation!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Recommendation: ${insight.recommendation}',
              style: const AppTextStyles.style(
                color: AppColors.hexFF475569,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _WebStatCard extends StatefulWidget {
  const _WebStatCard({required this.data});

  final _DashboardStatData data;

  @override
  State<_WebStatCard> createState() => _WebStatCardState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _WebStatCardState extends State<_WebStatCard> {
  bool _hovered = false;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.data.onTap,
        child: TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 220),
          tween: Tween<double>(begin: 0.985, end: _hovered ? 1.02 : 1.0),
          curve: Curves.easeOutCubic,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 210;
              final horizontalPadding = compact ? 12.0 : 14.0;
              final verticalPadding = compact ? 10.0 : 11.0;
              final iconSize = compact ? 19.0 : 20.0;
              final valueSize = compact ? 18.0 : 20.0;
              final labelSize = compact ? 12.5 : 13.0;

              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: verticalPadding,
                ),
                decoration: BoxDecoration(
                  borderRadius: AppRadius.circular(22),
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: _hovered
                        ? const [AppColors.hexFF2F6BEA, AppColors.hexFF4F8DF7]
                        : const [AppColors.hexFF4283F5, AppColors.hexFF4584F4],
                  ),
                  boxShadow: [
                    AppShadows.custom(
                      color: AppColors.primary.withValues(
                        alpha: _hovered ? 0.12 : 0.08,
                      ),
                      blurRadius: _hovered ? 18 : 12,
                      offset: Offset(0, _hovered ? 10 : 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: compact ? 34 : 38,
                          height: compact ? 34 : 38,
                          decoration: BoxDecoration(
                            color: AppColors.white.withValues(alpha: 0.20),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            widget.data.icon,
                            color: AppColors.white,
                            size: iconSize,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 145),
                              padding: const AppSpacingInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: widget.data.trendChipColor.withValues(
                                  alpha: 0.95,
                                ),
                                borderRadius: AppRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    widget.data.trendIcon,
                                    size: 11,
                                    color: AppColors.hexFF0F172A,
                                  ),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      widget.data.trendText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const AppTextStyles.style(
                                        color: AppColors.hexFF0F172A,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.data.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.style(
                        color: AppColors.white,
                        fontSize: valueSize,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.data.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.style(
                        color: AppColors.white.withValues(alpha: 0.74),
                        fontSize: labelSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        Icon(
                          widget.data.comparisonIsPositive
                              ? Icons.arrow_upward_rounded
                              : widget.data.comparisonIsNegative
                              ? Icons.arrow_downward_rounded
                              : Icons.horizontal_rule_rounded,
                          size: 12,
                          color: widget.data.comparisonColor,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            widget.data.comparisonText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.style(
                              color: widget.data.comparisonColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _DashboardPanel extends StatelessWidget {
  const _DashboardPanel({
    required this.title,
    required this.actionLabel,
    required this.child,
    this.onActionTap,
  });

  final String title;
  final String actionLabel;
  final Widget child;
  final VoidCallback? onActionTap;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(22),
        border: Border.all(color: AppColors.hexFFE9EEFF),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.03),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const AppTextStyles.style(
                    color: _textDark,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              InkWell(
                borderRadius: AppRadius.circular(8),
                onTap: onActionTap,
                child: Padding(
                  padding: const AppSpacingInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    actionLabel,
                    style: AppTextStyles.style(
                      color: AppColors.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      decoration: onActionTap != null
                          ? TextDecoration.underline
                          : TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _ActivityItem {
  const _ActivityItem({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
}

// Widget prive de support: factorise une partie de l'interface.
class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.item});

  final _ActivityItem item;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final content = Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: item.iconBackground,
            borderRadius: AppRadius.circular(16),
          ),
          child: Icon(item.icon, color: item.iconColor, size: 24),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const AppTextStyles.style(
                  color: _textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                item.subtitle,
                style: const AppTextStyles.style(
                  color: _textGrey,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (item.onTap == null) return content;

    return InkWell(
      borderRadius: AppRadius.circular(14),
      onTap: item.onTap,
      child: Padding(
        padding: const AppSpacingInsets.symmetric(vertical: 2),
        child: content,
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _NotificationItem {
  const _NotificationItem({
    required this.title,
    required this.subtitle,
    required this.target,
    required this.stateColor,
    required this.icon,
    required this.iconBackground,
  });

  final String title;
  final String subtitle;
  final String target;
  final Color stateColor;
  final IconData icon;
  final Color iconBackground;
}

// Widget prive de support: factorise une partie de l'interface.
class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, this.onTap});

  final _NotificationItem item;
  final VoidCallback? onTap;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final content = Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: item.iconBackground,
            borderRadius: AppRadius.circular(16),
          ),
          child: Icon(item.icon, color: item.stateColor, size: 25),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const AppTextStyles.style(
                  color: _textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                item.subtitle,
                style: const AppTextStyles.style(
                  color: _textGrey,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (onTap == null) return content;

    return InkWell(
      borderRadius: AppRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const AppSpacingInsets.symmetric(vertical: 2),
        child: content,
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _ListingTile extends StatelessWidget {
  const _ListingTile({required this.property});

  final Property property;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                property.nom,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const AppTextStyles.style(
                  color: _textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                property.lieu,
                style: const AppTextStyles.style(
                  color: _textGrey,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Text(
          '${property.prix} TND',
          style: const AppTextStyles.style(
            color: _textGrey,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock({
    required this.text,
    this.icon = Icons.inbox_rounded,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.symmetric(vertical: 22, horizontal: 18),
      decoration: BoxDecoration(
        color: AppColors.hexFFF8FAFF,
        borderRadius: AppRadius.circular(18),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28, color: AppColors.hexFF64748B),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const AppTextStyles.style(
              color: _textGrey,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _UserManagementItem {
  const _UserManagementItem({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.zone,
    required this.statusColor,
  });

  final int userId;
  final String name;
  final String email;
  final String role;
  final String status;
  final String? zone;
  final Color statusColor;
}

// Widget prive de support: factorise une partie de l'interface.
class _QuickActionItem {
  const _QuickActionItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

// Widget prive de support: factorise une partie de l'interface.
class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.hexFFF7FAFF,
        borderRadius: AppRadius.circular(999),
        border: Border.all(color: AppColors.hexFFE8EDF7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const AppTextStyles.style(
              color: AppColors.hexFF475569,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _CompactActionButton extends StatefulWidget {
  const _CompactActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_CompactActionButton> createState() => _CompactActionButtonState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _CompactActionButtonState extends State<_CompactActionButton> {
  bool _hovered = false;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: _hovered ? AppColors.hexFFEAF0FF : AppColors.hexFFF8FAFF,
          borderRadius: AppRadius.circular(14),
          border: Border.all(
            color: _hovered ? AppColors.hexFFBFD0FF : AppColors.hexFFE8EDF7,
          ),
        ),
        child: InkWell(
          borderRadius: AppRadius.circular(14),
          onTap: widget.onTap,
          child: Padding(
            padding: const AppSpacingInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  widget.label,
                  style: const AppTextStyles.style(
                    color: AppColors.hexFF1E293B,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _HoverLift extends StatefulWidget {
  const _HoverLift({required this.child});

  final Widget child;

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _HoverLiftState extends State<_HoverLift> {
  bool _hovered = false;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.01 : 1.0,
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _ChartPayload {
  const _ChartPayload({
    required this.usersSeries,
    required this.logementsSeries,
    required this.dayLabels,
    required this.dayTimestamps,
    required this.hasData,
  });

  const _ChartPayload.empty()
    : usersSeries = const [],
      logementsSeries = const [],
      dayLabels = const [],
      dayTimestamps = const [],
      hasData = false;

  final List<double> usersSeries;
  final List<double> logementsSeries;
  final List<String> dayLabels;
  final List<String> dayTimestamps;
  final bool hasData;
}

// Widget prive de support: factorise une partie de l'interface.
class _SaaSLineChart extends StatefulWidget {
  const _SaaSLineChart({
    required this.usersSeries,
    required this.logementsSeries,
    required this.dayLabels,
    required this.dayTimestamps,
  });

  final List<double> usersSeries;
  final List<double> logementsSeries;
  final List<String> dayLabels;
  final List<String> dayTimestamps;

  @override
  State<_SaaSLineChart> createState() => _SaaSLineChartState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _SaaSLineChartState extends State<_SaaSLineChart> {
  Offset? _hoverPosition;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final hasData =
        widget.usersSeries.length >= 2 &&
        widget.logementsSeries.length >= 2 &&
        widget.dayLabels.length >= 2 &&
        widget.dayTimestamps.length >= 2 &&
        (widget.usersSeries.any((v) => v > 0) ||
            widget.logementsSeries.any((v) => v > 0));
    if (!hasData) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.hexFFF8FAFF,
          borderRadius: AppRadius.circular(14),
          border: Border.all(color: AppColors.hexFFE8EDF7),
        ),
        alignment: Alignment.center,
        child: const Text(
          'No activity yet',
          style: AppTextStyles.style(
            color: AppColors.hexFF64748B,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final chartWidth = constraints.maxWidth <= 0
            ? 1.0
            : constraints.maxWidth;
        final maxTooltipLeft = (chartWidth - 120).clamp(0.0, chartWidth);
        return TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          builder: (context, progress, child) {
            return MouseRegion(
              onHover: (event) =>
                  setState(() => _hoverPosition = event.localPosition),
              onExit: (_) => setState(() => _hoverPosition = null),
              child: Stack(
                children: [
                  CustomPaint(
                    painter: _LineChartPainter(
                      usersSeries: widget.usersSeries,
                      logementsSeries: widget.logementsSeries,
                      progress: progress,
                      hoverPosition: _hoverPosition,
                    ),
                    child: const SizedBox.expand(),
                  ),
                  if (_hoverPosition != null)
                    Positioned(
                      left: (_hoverPosition!.dx + 10).clamp(
                        0.0,
                        maxTooltipLeft,
                      ),
                      top: (_hoverPosition!.dy - 36).clamp(0.0, 180.0),
                      child: Container(
                        padding: const AppSpacingInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.hexFF1E293B,
                          borderRadius: AppRadius.circular(10),
                        ),
                        child: Text(
                          '${_timestampAt(_hoverPosition!.dx, chartWidth)}  •  U:${_valueAt(widget.usersSeries, _hoverPosition!.dx, chartWidth)} • L:${_valueAt(widget.logementsSeries, _hoverPosition!.dx, chartWidth)}',
                          style: const AppTextStyles.style(
                            color: AppColors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _valueAt(List<double> values, double x, double width) {
    if (values.isEmpty) return '0';
    final idx = ((x / width) * (values.length - 1))
        .clamp(0, values.length - 1)
        .round();
    return values[idx].round().toString();
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _labelAt(double x, double width) {
    if (widget.dayLabels.isEmpty) return '--/--';
    final idx = ((x / width) * (widget.dayLabels.length - 1))
        .clamp(0, widget.dayLabels.length - 1)
        .round();
    return widget.dayLabels[idx];
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _timestampAt(double x, double width) {
    if (widget.dayTimestamps.isEmpty) return _labelAt(x, width);
    final idx = ((x / width) * (widget.dayTimestamps.length - 1))
        .clamp(0, widget.dayTimestamps.length - 1)
        .round();
    final raw = widget.dayTimestamps[idx];
    final date = DateTime.tryParse(raw);
    if (date == null) return _labelAt(x, width);
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month';
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.usersSeries,
    required this.logementsSeries,
    required this.progress,
    this.hoverPosition,
  });

  final List<double> usersSeries;
  final List<double> logementsSeries;
  final double progress;
  final Offset? hoverPosition;

  @override
  void paint(Canvas canvas, Size size) {
    final axisPaint = Paint()
      ..color = AppColors.hexFFE2E8F0
      ..strokeWidth = 1;
    final usersPaint = Paint()
      ..shader = const LinearGradient(
        colors: [AppColors.hexFF1D4ED8, AppColors.hexFF3B82F6],
      ).createShader(Offset.zero & size)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;
    final logementsPaint = Paint()
      ..shader = const LinearGradient(
        colors: [AppColors.hexFF0EA5E9, AppColors.hexFF1EC8FF],
      ).createShader(Offset.zero & size)
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke;

    for (var i = 1; i <= 4; i++) {
      final y = size.height * i / 5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), axisPaint);
    }

    // Execute cette etape metier puis retourne le resultat attendu.
    void drawSeries(List<double> values, Paint paint) {
      if (values.length < 2) return;
      final minValue = values.reduce((a, b) => a < b ? a : b);
      final maxValue = values.reduce((a, b) => a > b ? a : b);
      final span = (maxValue - minValue).abs() < 0.001
          ? 1.0
          : (maxValue - minValue);
      final points = <Offset>[];
      for (var i = 0; i < values.length; i++) {
        final x = size.width * (i / (values.length - 1));
        final normalized = (values[i] - minValue) / span;
        final y = size.height - (normalized * (size.height - 8)) - 4;
        points.add(Offset(x, y));
      }
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        final current = points[i];
        path.lineTo(current.dx, current.dy);
      }
      final metrics = path.computeMetrics().toList();
      if (metrics.isNotEmpty) {
        final segment = metrics.first.extractPath(
          0,
          metrics.first.length * progress.clamp(0.0, 1.0),
        );
        final fillPath = Path.from(segment)
          ..lineTo(points.last.dx, size.height)
          ..lineTo(points.first.dx, size.height)
          ..close();
        final fillPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.hexFF3B82F6.withValues(alpha: 0.22),
              AppColors.hexFF3B82F6.withValues(alpha: 0.03),
            ],
          ).createShader(Offset.zero & size)
          ..style = PaintingStyle.fill;
        canvas.drawPath(fillPath, fillPaint);
        canvas.drawPath(segment, paint);
      } else {
        canvas.drawPath(path, paint);
      }

      final pointFillPaint = Paint()..color = AppColors.white;
      final pointStrokePaint = Paint()
        ..color = paint == usersPaint
            ? AppColors.hexFF1D4ED8
            : AppColors.hexFF0EA5E9
        ..style = PaintingStyle.fill;
      for (final point in points) {
        canvas.drawCircle(point, 4.6, pointFillPaint);
        canvas.drawCircle(point, 4.0, pointStrokePaint);
      }

      if (hoverPosition != null) {
        final hoverX = hoverPosition!.dx.clamp(0.0, size.width);
        final hoverIndex = ((hoverX / size.width) * (points.length - 1))
            .round();
        final point = points[hoverIndex.clamp(0, points.length - 1)];
        canvas.drawCircle(point, 4.5, Paint()..color = AppColors.white);
        canvas.drawCircle(point, 3.0, Paint()..color = AppColors.hexFF1D4ED8);
      }
    }

    drawSeries(usersSeries, usersPaint);
    drawSeries(logementsSeries, logementsPaint);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return oldDelegate.usersSeries != usersSeries ||
        oldDelegate.logementsSeries != logementsSeries ||
        oldDelegate.progress != progress ||
        oldDelegate.hoverPosition != hoverPosition;
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _SaaSDonutChart extends StatelessWidget {
  const _SaaSDonutChart({required this.approvedRate, required this.centerText});

  final double approvedRate;
  final String centerText;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: approvedRate.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      builder: (context, animatedRate, child) {
        return SizedBox(
          width: 170,
          height: 170,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(170, 170),
                painter: _DonutPainter(approvedRate: animatedRate),
              ),
              Text(
                centerText,
                textAlign: TextAlign.center,
                style: const AppTextStyles.style(
                  color: AppColors.hexFF1E293B,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// Widget prive de support: factorise une partie de l'interface. de donut dissine
class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.approvedRate});

  final double approvedRate;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 18.0;
    final rect = Offset.zero & size;
    final startAngle = -3.1415926535 / 2;

    final basePaint = Paint()
      ..color = AppColors.hexFFE2E8F0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    final approvedPaint = Paint()
      ..color = AppColors.hexFF22C55E
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    final rejectedPaint = Paint()
      ..color = AppColors.hexFFFCA5A5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;

    canvas.drawArc(
      rect.deflate(stroke / 2),
      0,
      3.1415926535 * 2,
      false,
      basePaint,
    );
    final approvedSweep = (3.1415926535 * 2) * approvedRate.clamp(0.0, 1.0);
    canvas.drawArc(
      rect.deflate(stroke / 2),
      startAngle,
      approvedSweep,
      false,
      approvedPaint,
    );
    canvas.drawArc(
      rect.deflate(stroke / 2),
      startAngle + approvedSweep,
      (3.1415926535 * 2) - approvedSweep,
      false,
      rejectedPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.approvedRate != approvedRate;
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _OwnerManagementItem {
  const _OwnerManagementItem({
    required this.logementId,
    required this.ownerName,
    required this.propertyTitle,
    required this.city,
    required this.status,
    required this.statusColor,
    required this.amount,
    required this.property,
  });

  final int logementId;
  final String ownerName;
  final String propertyTitle;
  final String city;
  final String status;
  final Color statusColor;
  final String amount;
  final Property? property;
}

// Widget prive de support: factorise une partie de l'interface.
class _ManagementHeaderRow extends StatelessWidget {
  const _ManagementHeaderRow({required this.columns});

  final List<String> columns;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF5F7FB,
        borderRadius: AppRadius.circular(16),
      ),
      child: Row(
        children: columns
            .map(
              (label) => Expanded(
                child: Text(
                  label,
                  style: const AppTextStyles.style(
                    color: _textGrey,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _UserManagementTile extends StatelessWidget {
  const _UserManagementTile({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final _UserManagementItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.hexFFE8EDF7),
        borderRadius: AppRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.hexFFE8F0FF,
                  child: Text(
                    item.name.substring(0, 1).toUpperCase(),
                    style: const AppTextStyles.style(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const AppTextStyles.style(
                          color: _textDark,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const AppTextStyles.style(
                          color: _textGrey,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Text(
              item.role,
              style: const AppTextStyles.style(
                color: _textGrey,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _StatusBadge(text: item.status, color: item.statusColor),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _ActionButtons(
                onEdit: item.userId > 0 ? onEdit : null,
                onDelete: item.userId > 0 ? onDelete : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _OwnerManagementTile extends StatelessWidget {
  const _OwnerManagementTile({
    required this.item,
    required this.onViewDetails,
    required this.onEdit,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  final _OwnerManagementItem item;
  final VoidCallback onViewDetails;
  final VoidCallback onEdit;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final property = item.property;
    final imageUrl = property?.imageUrl ?? '';
    final details = <String>[
      item.city,
      if (property != null && property.type.trim().isNotEmpty) property.type,
      if (item.amount.trim().isNotEmpty && item.amount != '-') item.amount,
    ];

    return Container(
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.hexFFE8EDF7),
        borderRadius: AppRadius.circular(18),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 720;
          final info = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PreviewThumb(imageUrl: imageUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.propertyTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyles.style(
                        color: _textDark,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Owner: ${item.ownerName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyles.style(
                        color: _textGrey,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: details
                          .where((value) => value.trim().isNotEmpty)
                          .map((value) => _MetaBadge(label: value))
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          );

          final trailing = Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _StatusBadge(text: item.status, color: item.statusColor),
              _MiniActionButton(
                icon: Icons.visibility_outlined,
                color: AppColors.primary,
                label: 'Voir details',
                onTap: property != null ? onViewDetails : null,
              ),
              _MiniActionButton(
                icon: Icons.edit_outlined,
                color: AppColors.hexFF4F8DF7,
                label: 'Modifier',
                onTap: item.logementId > 0 ? onEdit : null,
              ),
              _ModerationButtons(
                canModerate: item.logementId > 0 && property != null,
                onApprove: onApprove,
                onReject: onReject,
              ),
              _MiniActionButton(
                icon: Icons.delete_outline_rounded,
                color: AppColors.hexFFFF5B5B,
                label: 'Supprimer',
                onTap: item.logementId > 0 ? onDelete : null,
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, const SizedBox(height: 14), trailing],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 5, child: info),
              const SizedBox(width: 16),
              Flexible(
                flex: 4,
                child: Align(alignment: Alignment.centerRight, child: trailing),
              ),
            ],
          );
        },
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _PreviewThumb extends StatelessWidget {
  const _PreviewThumb({required this.imageUrl});

  final String imageUrl;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.circular(14),
      child: Container(
        width: 72,
        height: 72,
        color: AppColors.hexFFF5F7FB,
        child: imageUrl.trim().isEmpty
            ? const Icon(Icons.home_work_rounded, color: _textGrey, size: 28)
            : Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, error, stackTrace) => const Icon(
                  Icons.broken_image_outlined,
                  color: _textGrey,
                  size: 28,
                ),
              ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label});

  final String label;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.hexFFF5F7FB,
        borderRadius: AppRadius.circular(999),
      ),
      child: Text(
        label,
        style: const AppTextStyles.style(
          color: _textGrey,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _OwnerPublicationSheet extends StatelessWidget {
  const _OwnerPublicationSheet({
    required this.item,
    required this.initialIntent,
  });

  final _OwnerManagementItem item;
  final _ModerationIntent initialIntent;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final property = item.property;
    if (property == null) {
      return const SizedBox.shrink();
    }

    final gallery = property.imageUrls.isNotEmpty
        ? property.imageUrls
        : (property.imageUrl.trim().isNotEmpty
              ? [property.imageUrl]
              : const <String>[]);

    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: AppSpacingInsets.fromLTRB(12, 24, 12, bottomPadding + 12),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.circular(28),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const AppSpacingInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.hexFFD6DCE8,
                        borderRadius: AppRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SheetGallery(imageUrls: gallery),
                  const SizedBox(height: 18),
                  Text(
                    property.nom,
                    style: const AppTextStyles.style(
                      color: _textDark,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Owner: ${item.ownerName}',
                    style: const AppTextStyles.style(
                      color: _textGrey,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _SheetInfoChip(
                        icon: Icons.location_on_outlined,
                        label: property.lieu,
                      ),
                      _SheetInfoChip(
                        icon: Icons.sell_outlined,
                        label: '${property.prix} TND',
                      ),
                      _SheetInfoChip(
                        icon: Icons.home_work_outlined,
                        label: property.type,
                      ),
                      _SheetInfoChip(
                        icon: Icons.schedule_rounded,
                        label: property.distance,
                      ),
                    ],
                  ),
                  if ((property.address ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _DetailSection(
                      title: 'Adresse',
                      child: Text(
                        property.address!,
                        style: const AppTextStyles.style(
                          color: _textGrey,
                          fontSize: 14,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _DetailSection(
                    title: 'Description',
                    child: Text(
                      property.description,
                      style: const AppTextStyles.style(
                        color: _textGrey,
                        fontSize: 14,
                        height: 1.6,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (property.facilities.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _DetailSection(
                      title: 'Equipements',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: property.facilities
                            .map((item) => _MetaBadge(label: item))
                            .toList(),
                      ),
                    ),
                  ],
                  if (property.rules.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _DetailSection(
                      title: 'Regles',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: property.rules
                            .map((item) => _MetaBadge(label: item))
                            .toList(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  _ModerationFooter(
                    initialIntent: initialIntent,
                    canModerate: item.logementId > 0,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _SheetGallery extends StatelessWidget {
  const _SheetGallery({required this.imageUrls});

  final List<String> imageUrls;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) {
      return Container(
        height: 210,
        decoration: BoxDecoration(
          color: AppColors.hexFFF5F7FB,
          borderRadius: AppRadius.circular(22),
        ),
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: _textGrey,
            size: 36,
          ),
        ),
      );
    }

    return SizedBox(
      height: 210,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: imageUrls.length,
        separatorBuilder: (_, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final imageUrl = imageUrls[index];
          return ClipRRect(
            borderRadius: AppRadius.circular(22),
            child: Container(
              width: 280,
              color: AppColors.hexFFF5F7FB,
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, error, stackTrace) => const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: _textGrey,
                    size: 32,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _SheetInfoChip extends StatelessWidget {
  const _SheetInfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.hexFFF5F7FB,
        borderRadius: AppRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.primary, size: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: const AppTextStyles.style(
              color: _textDark,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const AppTextStyles.style(
            color: _textDark,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        child,
      ],
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _ModerationFooter extends StatelessWidget {
  const _ModerationFooter({
    required this.initialIntent,
    required this.canModerate,
  });

  final _ModerationIntent initialIntent;
  final bool canModerate;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    if (!canModerate) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fermer'),
        ),
      );
    }

    final accentText = switch (initialIntent) {
      _ModerationIntent.approve => 'Verification avant approbation',
      _ModerationIntent.reject => 'Verification avant refus',
      _ModerationIntent.details => 'Consulte les details avant action',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          accentText,
          style: const AppTextStyles.style(
            color: _textGrey,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).pop(_ModerationIntent.reject),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Refuser'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () =>
                    Navigator.of(context).pop(_ModerationIntent.approve),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(
                  initialIntent == _ModerationIntent.approve
                      ? 'Confirmer'
                      : 'Approuver',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppTextStyles.style(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _ModerationButtons extends StatelessWidget {
  const _ModerationButtons({
    required this.canModerate,
    required this.onApprove,
    required this.onReject,
  });

  final bool canModerate;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MiniActionButton(
          icon: Icons.check_rounded,
          color: AppColors.hexFF22C55E,
          label: 'Approuver',
          onTap: canModerate ? onApprove : null,
        ),
        const SizedBox(width: 8),
        _MiniActionButton(
          icon: Icons.close_rounded,
          color: AppColors.hexFFFF5B5B,
          label: 'Refuser',
          onTap: canModerate ? onReject : null,
        ),
      ],
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _ActionButtons extends StatelessWidget {
  const _ActionButtons({this.onEdit, this.onDelete});

  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MiniActionButton(
          icon: Icons.edit_outlined,
          color: AppColors.primary,
          label: 'Modifier',
          onTap: onEdit,
        ),
        const SizedBox(width: 8),
        _MiniActionButton(
          icon: Icons.delete_outline_rounded,
          color: AppColors.hexFFFF5B5B,
          label: 'Supprimer',
          onTap: onDelete,
        ),
      ],
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _MiniActionButton extends StatelessWidget {
  const _MiniActionButton({
    required this.icon,
    required this.color,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback? onTap;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        borderRadius: AppRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: AppRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _AddEntityButton extends StatelessWidget {
  const _AddEntityButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        borderRadius: AppRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const AppSpacingInsets.symmetric(
            horizontal: 18,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.circular(18),
            boxShadow: [
              AppShadows.custom(
                color: AppColors.black.withValues(alpha: 0.04),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: AppColors.primary, size: 20),
              const SizedBox(width: 10),
              Text(
                label,
                style: const AppTextStyles.style(
                  color: _textDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _ManagementActionCard extends StatelessWidget {
  const _ManagementActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onTap;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(24),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: _primaryColor.withValues(alpha: 0.10),
              borderRadius: AppRadius.circular(16),
            ),
            child: Icon(icon, color: _primaryColor, size: 26),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const AppTextStyles.style(
              color: _textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const AppTextStyles.style(
              color: _textGrey,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: AppColors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: Text(
                buttonLabel,
                style: const AppTextStyles.style(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(18),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: AppRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const AppTextStyles.style(
                  color: _textGrey,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const AppTextStyles.style(
                  color: _textDark,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _AdminFormField extends StatelessWidget {
  const _AdminFormField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.validator,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final String? Function(String?)? validator;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const AppTextStyles.style(
            color: _textDark,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          validator:
              validator ??
              (value) {
                if ((value ?? '').trim().isEmpty) {
                  return '$label obligatoire';
                }
                return null;
              },
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: _textGrey),
            hintText: label,
            hintStyle: const AppTextStyles.style(
              color: AppColors.hexFF9CA3AF,
              fontWeight: FontWeight.w500,
            ),
            filled: true,
            fillColor: AppColors.hexFFF8FAFF,
            border: OutlineInputBorder(
              borderRadius: AppRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: AppRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.hexFFE5EAF3),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: AppRadius.circular(16),
              borderSide: const BorderSide(color: _primaryColor, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _ManagementQuickButton extends StatelessWidget {
  const _ManagementQuickButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.transparent,
      child: InkWell(
        borderRadius: AppRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: AppRadius.circular(18),
            border: Border.all(color: AppColors.hexFFE8EDF7),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _primaryColor.withValues(alpha: 0.10),
                  borderRadius: AppRadius.circular(14),
                ),
                child: Icon(icon, color: _primaryColor, size: 24),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const AppTextStyles.style(
                  color: _textDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
