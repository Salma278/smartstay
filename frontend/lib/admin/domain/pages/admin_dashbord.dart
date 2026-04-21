import 'package:flutter/material.dart';
import 'package:smartstay/admin/data/api_admin_dashboard_repository.dart';
import 'package:smartstay/admin/data/local_admin_dashboard_respositories.dart';
import 'package:smartstay/admin/domain/enteties/admin_dashboard_data.dart';
import 'package:smartstay/admin/pages/users_management_page.dart';
import 'package:smartstay/admin/pages/logements_management_page.dart';
import 'package:smartstay/admin/pages/reviews_management_page.dart';
import 'package:smartstay/admin/pages/colocation_requests_page.dart';
import 'package:smartstay/admin/pages/conversations_management_page.dart';
import 'package:smartstay/admin/pages/audit_logs_page.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';
import 'package:smartstay/views/auth/login_screen.dart';
import 'package:smartstay/views/chat/firebase_push_service.dart';
import 'package:smartstay/views/home/add_listing_page.dart';
import 'package:smartstay/views/home/property.dart';

const Color _primaryColor = AppColors.primary;
const Color _bgColor = Color(0xFFF5F7FB);
const Color _textDark = AppColors.titleDark;
const Color _textGrey = AppColors.muted;
const Color _cardColor = Colors.white;
const Color _sidebarIcon = Color(0xFF6B7280);

enum _ModerationIntent { details, approve, reject }

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({
    super.key,
    this.produits = const [],
    this.publications = const [],
  });

  final List<Property> produits;
  final List<Map<String, dynamic>> publications;

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final ApiAdminDashboardRepository _adminRepository =
      ApiAdminDashboardRepository();
  final ApiAuthRepository _authRepository = ApiAuthRepository();
  final FirebasePushService _pushService = FirebasePushService();
  final LocalAdminDashboardRepository _localRepository =
      const LocalAdminDashboardRepository();

  int _selectedSidebarIndex = 0;
  AdminDashboardData? _dashboardData;
  String? _errorMessage;
  String? _successMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _dashboardData = _buildFallbackDashboardData();
    _loadDashboard();
    _pushService.initialize();
  }

  AdminDashboardData get dashboardData =>
      _dashboardData ?? _buildFallbackDashboardData();

  Future<void> _loadDashboard({bool showLoader = true}) async {
    if (showLoader && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final data = await _adminRepository.fetchDashboardData();
      if (!mounted) return;

      setState(() {
        _dashboardData = data;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  AdminDashboardData _buildFallbackDashboardData() {
    return _localRepository.buildDashboardData(
      produits: widget.produits,
      publications: widget.publications,
    );
  }

  Future<void> _openAddLogement() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const AddListingPage()),
    );

    if (!mounted || result == null) return;

    await _loadDashboard(showLoader: false);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Logement cree avec succes')),
    );
  }

  Future<void> _approveLogement(int logementId) async {
    if (logementId <= 0) return;

    try {
      await _adminRepository.approveLogement(logementId);
      if (!mounted) return;
      setState(() {
        _successMessage = 'Logement approuve avec succes';
      });
      await _loadDashboard(showLoader: false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _rejectLogement(int logementId) async {
    if (logementId <= 0) return;

    try {
      await _adminRepository.rejectLogement(logementId);
      if (!mounted) return;
      setState(() {
        _successMessage = 'Logement refuse avec succes';
      });
      await _loadDashboard(showLoader: false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  int get totalProperties => dashboardData.totalProperties;

  int get totalFavorites => dashboardData.totalFavorites;

  int get totalApproved => dashboardData.totalApproved;

  int get totalRejected => dashboardData.totalRejected;

  int get ownerOffers => dashboardData.ownerOffers;

  int get pendingItems => dashboardData.pendingItems;

  int get totalStudents => dashboardData.totalStudents;

  double get averagePrice => dashboardData.averagePrice;

  List<_ActivityItem> get recentActivities {
    final items = dashboardData.recentActivities.map((item) {
      switch (item.type) {
        case 'user':
          return _ActivityItem(
            icon: Icons.person_add_alt_1_rounded,
            iconColor: _primaryColor,
            iconBackground: const Color(0xFFE8F0FF),
            title: item.title,
            subtitle: item.subtitle,
          );
        case 'reservation':
          return _ActivityItem(
            icon: Icons.event_available_rounded,
            iconColor: const Color(0xFF43B95C),
            iconBackground: const Color(0xFFEAF9EF),
            title: item.title,
            subtitle: item.subtitle,
          );
        default:
          return _ActivityItem(
            icon: Icons.add_box_rounded,
            iconColor: _primaryColor,
            iconBackground: const Color(0xFFE2EAFF),
            title: item.title,
            subtitle: item.subtitle,
          );
      }
    }).toList();

    if (items.isEmpty) {
      return const [
        _ActivityItem(
          icon: Icons.history_rounded,
          iconColor: AppColors.primary,
          iconBackground: Color(0xFFE8F0FF),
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
            stateColor: item.status == 'pending'
                ? const Color(0xFFF59E0B)
                : const Color(0xFF22C55E),
            icon: item.status == 'pending'
                ? Icons.pending_actions_rounded
                : Icons.check_circle_rounded,
            iconBackground: item.status == 'pending'
                ? const Color(0xFFFFF4DE)
                : const Color(0xFFE9F8EF),
          ),
        )
        .toList();
  }

  List<Property> get latestProperties => dashboardData.latestProperties;

  List<_UserManagementItem> get userManagementItems {
    if (dashboardData.userManagementItems.isEmpty) {
      return const [
        _UserManagementItem(
          userId: 0,
          name: 'Aucun utilisateur',
          email: 'Aucune donnee disponible',
          role: 'Etudiant',
          status: 'Inactif',
          statusColor: Color(0xFF9CA3AF),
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
        statusColor: isBlocked
            ? const Color(0xFFFF5B5B)
            : isActive
            ? const Color(0xFF22C55E)
            : const Color(0xFFF59E0B),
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
          statusColor: Color(0xFF9CA3AF),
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
            ? const Color(0xFF22C55E)
            : status == 'rejete'
            ? const Color(0xFFFF5B5B)
            : const Color(0xFFF59E0B),
        amount: item.amount,
        property: item.property,
      );
    }).toList();
  }

  Future<void> _openModerationSheet(
    _OwnerManagementItem item, {
    _ModerationIntent initialIntent = _ModerationIntent.details,
  }) async {
    final property = item.property;
    if (property == null) return;

    final result = await showModalBottomSheet<_ModerationIntent>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _OwnerPublicationSheet(
        item: item,
        initialIntent: initialIntent,
      ),
    );

    if (!mounted || result == null) return;

    if (result == _ModerationIntent.approve) {
      await _approveLogement(item.logementId);
    } else if (result == _ModerationIntent.reject) {
      await _rejectLogement(item.logementId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 1100;
    final isTablet = screenWidth >= 760;
    final hasNoData = _isLoading && _dashboardData == null;

    if (hasNoData) {
      return const Scaffold(
        backgroundColor: _bgColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Row(
          children: [
            _Sidebar(
              selectedIndex: _selectedSidebarIndex,
              onSelect: (index) {
                setState(() => _selectedSidebarIndex = index);
              },
              onBack: () {
                _authRepository.clearSession().whenComplete(() {
                  if (!mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                });
              },
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(isDesktop: isDesktop),
                    const SizedBox(height: 22),
                    if (_errorMessage != null) ...[
                      _buildErrorBanner(),
                      const SizedBox(height: 22),
                    ],
                    if (_successMessage != null) ...[
                      _buildSuccessBanner(),
                      const SizedBox(height: 22),
                    ],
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
      ),
    );
  }

  Widget _buildHeader({required bool isDesktop}) {
    final title = switch (_selectedSidebarIndex) {
      1 => 'Gestion des logements',
      2 => 'Notifications administrateur',
      3 => 'Gestion utilisateurs et proprietaires',
      _ => 'Tableau de bord',
    };
    final subtitle = switch (_selectedSidebarIndex) {
      1 => 'Consultez les logements recents et le suivi des proprietaires',
      2 => 'Retrouvez les activites recentes et les demandes en attente',
      3 => 'Ajoutez, modifiez et supprimez les comptes depuis cette vue',
      _ => 'Bienvenue dans votre espace administrateur',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF2D67E8), Color(0xFF4584F4)],
        ),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withOpacity(0.18),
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

  Widget _buildHeaderTitles({required String title, required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const TextStyle(
            color: Color(0xFFD9E6FF),
            fontSize: 18,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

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
        return [
          _buildNotificationsSection(isDesktop: isDesktop),
        ];
      case 3:
        return [
          _buildManagementSection(isDesktop: isDesktop),
        ];
      default:
        return [
          _buildStatsRow(isDesktop: isDesktop, isTablet: isTablet),
          const SizedBox(height: 22),
          _buildMainGrid(isDesktop: isDesktop),
          const SizedBox(height: 22),
          _buildManagementGrid(isDesktop: isDesktop),
        ];
    }
  }

  Widget _buildErrorBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFFF59E0B)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Affichage en mode secours: $_errorMessage',
              style: const TextStyle(
                color: _textDark,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => _loadDashboard(),
            child: const Text('Reessayer'),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF9EF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF22C55E).withOpacity(0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF22C55E)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _successMessage ?? '',
              style: const TextStyle(
                color: _textDark,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _successMessage = null),
            icon: const Icon(Icons.close_rounded, color: _textGrey),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderActions({required bool compact}) {
    final searchBox = Container(
      width: compact ? double.infinity : 330,
      height: 60,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const SizedBox(width: 10),
          const Icon(Icons.search_rounded, color: Colors.white70, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: double.infinity,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Text(
                'Rechercher...',
                style: TextStyle(
                  color: Color(0xFF9CA3AF),
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final profileChip = Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: Colors.white,
            child: Icon(
              Icons.admin_panel_settings_rounded,
              color: AppColors.primary,
              size: 20,
            ),
          ),
          SizedBox(width: 12),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Admin',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Connecte',
                style: TextStyle(
                  color: Color(0xFFD9E6FF),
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

  Widget _buildStatsRow({required bool isDesktop, required bool isTablet}) {
    final cards = [
      _DashboardStatData(
        icon: Icons.groups_rounded,
        value: '${totalStudents + ownerOffers + 1}',
        label: 'Users',
      ),
      _DashboardStatData(
        icon: Icons.school_rounded,
        value: '$totalStudents',
        label: 'Students',
      ),
      _DashboardStatData(
        icon: Icons.home_rounded,
        value: '$totalProperties',
        label: 'Props',
      ),
      _DashboardStatData(
        icon: Icons.more_horiz_rounded,
        value: '$pendingItems',
        label: 'Pending',
      ),
    ];

    final crossAxisCount = isDesktop ? 4 : (isTablet ? 2 : 1);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: 18,
        crossAxisSpacing: 18,
        childAspectRatio: isDesktop ? 2.2 : 2.9,
      ),
      itemCount: cards.length,
      itemBuilder: (context, index) => _WebStatCard(data: cards[index]),
    );
  }

  Widget _buildMainGrid({required bool isDesktop}) {
    final leftColumn = Column(
      children: [
        _DashboardPanel(
          title: 'Activite recente',
          actionLabel: 'Voir tout',
          onActionTap: () => setState(() => _selectedSidebarIndex = 2),
          child: Column(
            children: recentActivities
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _ActivityTile(item: item),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 22),
        _DashboardPanel(
          title: 'Notifications d\'approbation',
          actionLabel: 'Voir tout',
          onActionTap: () => setState(() => _selectedSidebarIndex = 2),
          child: Column(
            children: approvalNotifications
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _NotificationTile(item: item),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );

    final rightColumn = Column(
      children: [
        _DashboardPanel(
          title: 'Resume',
          actionLabel: 'Voir tout',
          onActionTap: () => _showActionMessage('Resume'),
          child: Column(
            children: [
              _SummaryRow(color: _primaryColor, label: 'Admin', value: '1'),
              _SummaryRow(
                color: const Color(0xFF4F8DF7),
                label: 'Etudiants',
                value: '$totalStudents',
              ),
              _SummaryRow(
                color: const Color(0xFF43B95C),
                label: 'Approuves',
                value: '$totalApproved',
              ),
              _SummaryRow(
                color: const Color(0xFFFF5B5B),
                label: 'Rejetes',
                value: '$totalRejected',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        _DashboardPanel(
          title: 'Dernieres annonces',
          actionLabel: 'Voir tout',
          onActionTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LogementsManagementPage()),
          ),
          child: latestProperties.isEmpty
              ? const _EmptyBlock(text: 'Aucune annonce disponible')
              : Column(
                  children: latestProperties
                      .map(
                        (property) => Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: _ListingTile(property: property),
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: leftColumn),
          const SizedBox(width: 22),
          Expanded(child: rightColumn),
        ],
      );
    }

    return Column(
      children: [leftColumn, const SizedBox(height: 22), rightColumn],
    );
  }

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
        MaterialPageRoute(builder: (_) => const LogementsManagementPage()),
      ),
      child: latestProperties.isEmpty
          ? const _EmptyBlock(text: 'Aucun logement disponible')
          : Column(
              children: latestProperties
                  .map(
                    (property) => Padding(
                      padding: const EdgeInsets.only(bottom: 18),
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
        MaterialPageRoute(builder: (_) => const LogementsManagementPage()),
      ),
      child: Column(
        children: [
          const _ManagementHeaderRow(
            columns: ['Proprietaire', 'Annonce', 'Statut', 'Action'],
          ),
          const SizedBox(height: 10),
          ...ownerManagementItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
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

  Widget _buildNotificationsSection({required bool isDesktop}) {
    final summaryCards = Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        _InfoChip(
          icon: Icons.notifications_active_rounded,
          label: 'Notifications',
          value: '${approvalNotifications.length}',
          color: const Color(0xFFF59E0B),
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
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ConversationsManagementPage()),
      ),
      child: Column(
        children: recentActivities
            .map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _ActivityTile(item: item),
              ),
            )
            .toList(),
      ),
    );

    final notificationPanel = _DashboardPanel(
      title: 'Notifications d\'approbation',
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ConversationsManagementPage()),
      ),
      child: Column(
        children: approvalNotifications
            .map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _NotificationTile(item: item),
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

  Widget _buildManagementGrid({required bool isDesktop}) {
    final usersPanel = _DashboardPanel(
      title: 'Gestion des utilisateurs',
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const UsersManagementPage()),
      ),
      child: Column(
        children: [
          const _ManagementHeaderRow(
            columns: ['Utilisateur', 'Role', 'Statut', 'Action'],
          ),
          const SizedBox(height: 10),
          ...userManagementItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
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
      title: 'Gestion des proprietaires',
      actionLabel: 'Voir tout',
      onActionTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LogementsManagementPage()),
      ),
      child: Column(
        children: [
          const _ManagementHeaderRow(
            columns: ['Proprietaire', 'Annonce', 'Statut', 'Action'],
          ),
          const SizedBox(height: 10),
          ...ownerManagementItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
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

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: usersPanel),
          const SizedBox(width: 22),
          Expanded(child: ownersPanel),
        ],
      );
    }

    return Column(
      children: [usersPanel, const SizedBox(height: 22), ownersPanel],
    );
  }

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
          MaterialPageRoute(builder: (_) => const UsersManagementPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.home_rounded,
        label: 'Logements',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LogementsManagementPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.star_rounded,
        label: 'Avis',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ReviewsManagementPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.group_rounded,
        label: 'Colocations',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ColocationRequestsPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.chat_rounded,
        label: 'Conversations',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ConversationsManagementPage()),
        ),
      ),
      _ManagementQuickButton(
        icon: Icons.policy_rounded,
        label: 'Audit Logs',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AuditLogsPage()),
        ),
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
              crossAxisCount: isDesktop ? 3 : (MediaQuery.of(context).size.width > 600 ? 2 : 1),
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
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 20,
          ),
          backgroundColor: Colors.transparent,
          child: Container(
            width: 460,
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 620),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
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
                            color: _primaryColor.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(14),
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
                                style: const TextStyle(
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
                                style: const TextStyle(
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
                        if (password.length < 8) {
                          return 'Minimum 8 caracteres';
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

                          try {
                            if (entityType == 'Etudiant') {
                              await _adminRepository.createStudent(
                                nom: nomCtrl.text,
                                prenom: prenomCtrl.text,
                                email: emailCtrl.text,
                                password: passwordCtrl.text,
                                phone: numeroCtrl.text,
                              );
                            } else {
                              await _adminRepository.createOwner(
                                nom: nomCtrl.text,
                                prenom: prenomCtrl.text,
                                email: emailCtrl.text,
                                password: passwordCtrl.text,
                                phone: numeroCtrl.text,
                                agencyName: agenceCtrl.text,
                                address: adresseCtrl.text,
                              );
                            }

                            await _loadDashboard(showLoader: false);
                            if (!mounted) return;
                            setState(() {
                              _successMessage = 'Compte cree avec succes.';
                            });
                          } catch (error) {
                            if (!mounted) return;
                            setState(() => _successMessage = null);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  error.toString().replaceFirst(
                                    'Exception: ',
                                    '',
                                  ),
                                ),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Ajouter',
                          style: TextStyle(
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

  Future<void> _editDashboardUser(_UserManagementItem item) async {
    if (item.userId <= 0) {
      return;
    }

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

    try {
      await _adminRepository.updateUser(item.userId, {
        'username': usernameCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
      });
      await _loadDashboard(showLoader: false);
      if (!mounted) return;
      setState(() => _successMessage = 'Utilisateur modifie avec succes');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _deleteDashboardUser(_UserManagementItem item) async {
    if (item.userId <= 0) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Supprimer utilisateur'),
        content: Text('Supprimer ${item.name} ?'),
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

    try {
      await _adminRepository.deleteUser(item.userId);
      await _loadDashboard(showLoader: false);
      if (!mounted) return;
      setState(() => _successMessage = 'Utilisateur supprime avec succes');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _deleteDashboardLogement(_OwnerManagementItem item) async {
    if (item.logementId <= 0) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Supprimer logement'),
        content: Text('Supprimer "${item.propertyTitle}" ?'),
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

    try {
      await _adminRepository.deleteLogement(item.logementId);
      await _loadDashboard(showLoader: false);
      if (!mounted) return;
      setState(() => _successMessage = 'Logement supprime avec succes');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _editDashboardLogement(_OwnerManagementItem item) async {
    if (item.logementId <= 0) return;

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
                    value: type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(value: 'studio', child: Text('Studio')),
                      DropdownMenuItem(value: 'appartement', child: Text('Appartement')),
                      DropdownMenuItem(value: 'colocation', child: Text('Colocation')),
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

    try {
      await _adminRepository.updateLogement(item.logementId, {
        'title': titleCtrl.text.trim(),
        'city': cityCtrl.text.trim(),
        'price': double.parse(priceCtrl.text.trim()),
        'details': type,
        'description': descCtrl.text.trim(),
      });
      await _loadDashboard(showLoader: false);
      if (!mounted) return;
      setState(() => _successMessage = 'Logement modifie avec succes');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _showActionMessage(String action) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$action ouvert')));
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onBack,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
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
            label: 'Notif',
            selected: selectedIndex == 2,
            onTap: () => onSelect(2),
          ),
          const SizedBox(height: 16),
          _SidebarButton(
            icon: Icons.person_rounded,
            label: 'Gestion',
            selected: selectedIndex == 3,
            onTap: () => onSelect(3),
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

class _SidebarButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF0F4FF) : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: selected ? AppColors.primary : _sidebarIcon,
                size: 26,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? AppColors.primary : _sidebarIcon,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardStatData {
  const _DashboardStatData({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;
}

class _WebStatCard extends StatelessWidget {
  const _WebStatCard({required this.data});

  final _DashboardStatData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF2F6BEA), Color(0xFF4283F5)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.14),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(data.icon, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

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
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 24,
            offset: const Offset(0, 14),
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
                  style: const TextStyle(
                    color: _textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onActionTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    actionLabel,
                    style: TextStyle(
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
          const SizedBox(height: 22),
          child,
        ],
      ),
    );
  }
}

class _ActivityItem {
  const _ActivityItem({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String subtitle;
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.item});

  final _ActivityItem item;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: item.iconBackground,
            borderRadius: BorderRadius.circular(16),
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
                style: const TextStyle(
                  color: _textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                item.subtitle,
                style: const TextStyle(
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
  }
}

class _NotificationItem {
  const _NotificationItem({
    required this.title,
    required this.subtitle,
    required this.stateColor,
    required this.icon,
    required this.iconBackground,
  });

  final String title;
  final String subtitle;
  final Color stateColor;
  final IconData icon;
  final Color iconBackground;
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item});

  final _NotificationItem item;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: item.iconBackground,
            borderRadius: BorderRadius.circular(16),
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
                style: const TextStyle(
                  color: _textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                item.subtitle,
                style: const TextStyle(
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
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: _textGrey,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: _textGrey,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ListingTile extends StatelessWidget {
  const _ListingTile({required this.property});

  final Property property;

  @override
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
                style: const TextStyle(
                  color: _textDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                property.lieu,
                style: const TextStyle(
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
          style: const TextStyle(
            color: _textGrey,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: _textGrey,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _UserManagementItem {
  const _UserManagementItem({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    required this.statusColor,
  });

  final int userId;
  final String name;
  final String email;
  final String role;
  final String status;
  final Color statusColor;
}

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

class _ManagementHeaderRow extends StatelessWidget {
  const _ManagementHeaderRow({required this.columns});

  final List<String> columns;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: columns
            .map(
              (label) => Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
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
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE8EDF7)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFFE8F0FF),
                  child: Text(
                    item.name.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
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
                        style: const TextStyle(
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
                        style: const TextStyle(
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
              style: const TextStyle(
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
  Widget build(BuildContext context) {
    final property = item.property;
    final imageUrl = property?.imageUrl ?? '';
    final details = <String>[
      item.city,
      if (property != null && property.type.trim().isNotEmpty) property.type,
      if (item.amount.trim().isNotEmpty && item.amount != '-') item.amount,
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE8EDF7)),
        borderRadius: BorderRadius.circular(18),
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
                      style: const TextStyle(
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
                      style: const TextStyle(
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
                color: const Color(0xFF4F8DF7),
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
                color: const Color(0xFFFF5B5B),
                label: 'Supprimer',
                onTap: item.logementId > 0 ? onDelete : null,
              ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                info,
                const SizedBox(height: 14),
                trailing,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 5, child: info),
              const SizedBox(width: 16),
              Flexible(flex: 4, child: Align(alignment: Alignment.centerRight, child: trailing)),
            ],
          );
        },
      ),
    );
  }
}

class _PreviewThumb extends StatelessWidget {
  const _PreviewThumb({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 72,
        height: 72,
        color: const Color(0xFFF5F7FB),
        child: imageUrl.trim().isEmpty
            ? const Icon(
                Icons.home_work_rounded,
                color: _textGrey,
                size: 28,
              )
            : Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: _textGrey,
                  size: 28,
                ),
              ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FB),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: _textGrey,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _OwnerPublicationSheet extends StatelessWidget {
  const _OwnerPublicationSheet({
    required this.item,
    required this.initialIntent,
  });

  final _OwnerManagementItem item;
  final _ModerationIntent initialIntent;

  @override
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
        padding: EdgeInsets.fromLTRB(12, 24, 12, bottomPadding + 12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD6DCE8),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SheetGallery(imageUrls: gallery),
                  const SizedBox(height: 18),
                  Text(
                    property.nom,
                    style: const TextStyle(
                      color: _textDark,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Owner: ${item.ownerName}',
                    style: const TextStyle(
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
                        style: const TextStyle(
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
                      style: const TextStyle(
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

class _SheetGallery extends StatelessWidget {
  const _SheetGallery({required this.imageUrls});

  final List<String> imageUrls;

  @override
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) {
      return Container(
        height: 210,
        decoration: BoxDecoration(
          color: const Color(0xFFF5F7FB),
          borderRadius: BorderRadius.circular(22),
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
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final imageUrl = imageUrls[index];
          return ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Container(
              width: 280,
              color: const Color(0xFFF5F7FB),
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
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

class _SheetInfoChip extends StatelessWidget {
  const _SheetInfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.primary, size: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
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

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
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

class _ModerationFooter extends StatelessWidget {
  const _ModerationFooter({
    required this.initialIntent,
    required this.canModerate,
  });

  final _ModerationIntent initialIntent;
  final bool canModerate;

  @override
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
          style: const TextStyle(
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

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
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MiniActionButton(
          icon: Icons.check_rounded,
          color: const Color(0xFF22C55E),
          label: 'Approuver',
          onTap: canModerate ? onApprove : null,
        ),
        const SizedBox(width: 8),
        _MiniActionButton(
          icon: Icons.close_rounded,
          color: const Color(0xFFFF5B5B),
          label: 'Refuser',
          onTap: canModerate ? onReject : null,
        ),
      ],
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({this.onEdit, this.onDelete});

  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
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
          color: Color(0xFFFF5B5B),
          label: 'Supprimer',
          onTap: onDelete,
        ),
      ],
    );
  }
}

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
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }
}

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
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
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
                style: const TextStyle(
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
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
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
              color: _primaryColor.withOpacity(0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: _primaryColor, size: 26),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: _textDark,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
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
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: Text(
                buttonLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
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
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: _textGrey,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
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
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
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
            hintStyle: const TextStyle(
              color: Color(0xFF9CA3AF),
              fontWeight: FontWeight.w500,
            ),
            filled: true,
            fillColor: const Color(0xFFF8FAFF),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE5EAF3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _primaryColor, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}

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
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE8EDF7)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _primaryColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: _primaryColor, size: 24),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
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
