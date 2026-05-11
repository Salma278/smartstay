/*
 *  Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran admin: gere les interactions utilisateur et affiche les donnees metier.
import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_admin_usecase.dart';
import 'package:smartstay/admin/domain/usecases/close_report_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_reports_usecase.dart';
import 'package:smartstay/admin/domain/usecases/resolve_report_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/constants/app_color.dart';

// Widget page: point d'entree de cet ecran admin.
class ReportsManagementPage extends StatefulWidget {
  ReportsManagementPage({
    super.key,
    GetReportsUseCase? getReportsUseCase,
    ResolveReportUseCase? resolveReportUseCase,
    CloseReportUseCase? closeReportUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
    CanManageAdminUseCase? canManageAdminUseCase,
  }) : _getReportsUseCase =
           getReportsUseCase ?? InjectionContainer.I.admin.getReportsUseCase,
       _resolveReportUseCase =
           resolveReportUseCase ??
           InjectionContainer.I.admin.resolveReportUseCase,
       _closeReportUseCase =
           closeReportUseCase ?? InjectionContainer.I.admin.closeReportUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase,
       _canManageAdminUseCase =
           canManageAdminUseCase ??
           InjectionContainer.I.admin.canManageAdminUseCase;

  final GetReportsUseCase _getReportsUseCase;
  final ResolveReportUseCase _resolveReportUseCase;
  final CloseReportUseCase _closeReportUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;
  final CanManageAdminUseCase _canManageAdminUseCase;

  @override
  State<ReportsManagementPage> createState() => _ReportsManagementPageState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _ReportsManagementPageState extends State<ReportsManagementPage> {
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _reports = [];
  AdminAccessProfile? _accessProfile;
  String _selectedStatus = '';
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalReports = 0;

  // Demarre la page: charge le contexte initial (profil, droits, puis donnees).
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  // Verifie les droits d'acces puis lance le premier chargement des donnees.
  Future<void> _initialize() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final profile = await widget._getAdminAccessProfileUseCase();
      if (!mounted) return;
      if (!widget._canManageAdminUseCase(profile)) {
        setState(() {
          _accessProfile = profile;
          _errorMessage = 'Acces reserve au super administrateur';
          _isLoading = false;
        });
        return;
      }
      setState(() => _accessProfile = profile);
      await _loadReports();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanManageReports() {
    final profile = _accessProfile;
    final allowed = profile != null && widget._canManageAdminUseCase(profile);
    if (allowed) return true;
    showAdminError(context, 'Acces reserve au super administrateur');
    return false;
  }

  // Recupere les donnees depuis le backend puis met a jour l'etat de l'interface.
  Future<void> _loadReports() async {
    final profile = _accessProfile;
    if (profile != null && !widget._canManageAdminUseCase(profile)) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Acces reserve au super administrateur';
        _isLoading = false;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final result = await widget._getReportsUseCase(
        status: _selectedStatus.isEmpty ? null : _selectedStatus,
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        page: _currentPage,
      );
      if (!mounted) return;
      setState(() {
        _reports = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _totalReports = result['meta']?['pagination']?['total'] ?? 0;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<void> _resolveReport(int reportId) async {
    if (!_ensureCanManageReports()) return;

    try {
      await widget._resolveReportUseCase(reportId);
      if (!mounted) return;
      await _loadReports();
      if (!mounted) return;
      showAdminSuccess(context, 'Signalement resolu');
    } catch (e) {
      if (!mounted) return;
      showAdminError(
        context,
        'Erreur resolution: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<void> _closeReport(int reportId) async {
    if (!_ensureCanManageReports()) return;

    try {
      await widget._closeReportUseCase(reportId);
      if (!mounted) return;
      await _loadReports();
      if (!mounted) return;
      showAdminSuccess(context, 'Signalement ferme');
    } catch (e) {
      if (!mounted) return;
      showAdminError(
        context,
        'Erreur fermeture: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'resolved':
        return AppColors.hexFF16A34A;
      case 'rejected':
        return AppColors.hexFFDC2626;
      case 'in_review':
        return AppColors.hexFF0EA5E9;
      default:
        return AppColors.hexFFF59E0B;
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _statusLabel(String status) {
    switch (status) {
      case 'resolved':
        return 'Résolu';
      case 'rejected':
        return 'Rejeté';
      case 'in_review':
        return 'En revue';
      default:
        return 'En attente';
    }
  }

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalReports / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: AppColors.hexFFF4F6FB,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        surfaceTintColor: AppColors.white,
        title: const Text(
          'Gestion des signalements',
          style: AppTextStyles.style(
            fontWeight: FontWeight.w700,
            color: AppColors.hexFF1E293B,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.hexFF1E293B),
        actions: [
          IconButton(
            onPressed: _loadReports,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const AppSpacingInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: AppColors.white,
              border: Border(bottom: BorderSide(color: AppColors.hexFFE7ECF3)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => _loadReports(),
                  decoration: InputDecoration(
                    hintText: 'Rechercher signalements...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: AppColors.hexFFF8FAFE,
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.hexFFE2E8F0,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.hexFFE2E8F0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _selectedStatus,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.hexFFF8FAFE,
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.hexFFE2E8F0,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.hexFFE2E8F0,
                      ),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: '',
                      child: Text('Tous les statuts'),
                    ),
                    DropdownMenuItem(
                      value: 'pending',
                      child: Text('En attente'),
                    ),
                    DropdownMenuItem(
                      value: 'in_review',
                      child: Text('En revue'),
                    ),
                    DropdownMenuItem(value: 'resolved', child: Text('Résolus')),
                    DropdownMenuItem(value: 'rejected', child: Text('Rejetés')),
                  ],
                  onChanged: (value) {
                    setState(() => _selectedStatus = value ?? '');
                    _loadReports();
                  },
                ),
              ],
            ),
          ),
          if (_errorMessage != null) buildAdminInlineError(_errorMessage!),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _reports.isEmpty
                ? const Center(
                    child: Text(
                      'Aucun signalement',
                      style: AppTextStyles.style(color: AppColors.hexFF64748B),
                    ),
                  )
                : ListView.separated(
                    padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 18),
                    itemCount: _reports.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) {
                      final report = _reports[idx];
                      final status = (report['status'] ?? 'pending').toString();
                      final title = (report['title'] ?? 'Signalement')
                          .toString();
                      final type = (report['type'] ?? 'OTHER').toString();
                      final reason = (report['reason'] ?? 'Aucune raison')
                          .toString();
                      final reporter =
                          (report['reported_by']?['username'] ?? 'N/A')
                              .toString();

                      return Container(
                        padding: const AppSpacingInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: AppRadius.circular(16),
                          border: Border.all(color: AppColors.hexFFE7ECF3),
                          boxShadow: const [
                            AppShadows.custom(
                              color: AppColors.hex120F172A,
                              blurRadius: 14,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: AppColors.hexFFFFF4DE,
                                borderRadius: AppRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.report_problem_rounded,
                                color: AppColors.hexFFF59E0B,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const AppTextStyles.style(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.hexFF1E293B,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding:
                                            const AppSpacingInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                        decoration: BoxDecoration(
                                          color: _statusColor(status),
                                          borderRadius: AppRadius.circular(999),
                                        ),
                                        child: Text(
                                          _statusLabel(status),
                                          style: const AppTextStyles.style(
                                            color: AppColors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Type: $type • Signalé par: $reporter',
                                    style: const AppTextStyles.style(
                                      color: AppColors.hexFF64748B,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    reason,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const AppTextStyles.style(
                                      color: AppColors.hexFF334155,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (status == 'pending' ||
                                          status == 'in_review')
                                        FilledButton.icon(
                                          onPressed: () =>
                                              _resolveReport(report['id']),
                                          icon: const Icon(
                                            Icons.check_rounded,
                                            size: 18,
                                          ),
                                          label: const Text('Résoudre'),
                                        ),
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            _closeReport(report['id']),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(
                                            0xFFB45309,
                                          ),
                                          side: const BorderSide(
                                            color: AppColors.hexFFFCD34D,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Fermer'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            color: AppColors.white,
            padding: const AppSpacingInsets.fromLTRB(8, 8, 8, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _currentPage > 0
                      ? () {
                          setState(() => _currentPage--);
                          _loadReports();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text(
                  'Page ${_currentPage + 1}/$maxPage',
                  style: const AppTextStyles.style(
                    color: AppColors.hexFF334155,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  onPressed: _currentPage < maxPage - 1
                      ? () {
                          setState(() => _currentPage++);
                          _loadReports();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Nettoie les controllers pour eviter les fuites memoire quand la page se ferme.
  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }
}
