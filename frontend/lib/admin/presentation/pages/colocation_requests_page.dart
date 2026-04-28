import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/entities/admin_student_publication.dart';
import 'package:smartstay/admin/domain/usecases/approve_colocation_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_colocation_requests_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_colocation_request_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';

class ColocationRequestsPage extends StatefulWidget {
  ColocationRequestsPage({
    super.key,
    GetColocationRequestsUseCase? getColocationRequestsUseCase,
    ApproveColocationRequestUseCase? approveColocationRequestUseCase,
    RejectColocationRequestUseCase? rejectColocationRequestUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
  }) : _getColocationRequestsUseCase =
           getColocationRequestsUseCase ??
           InjectionContainer.I.admin.getColocationRequestsUseCase,
       _approveColocationRequestUseCase =
           approveColocationRequestUseCase ??
           InjectionContainer.I.admin.approveColocationRequestUseCase,
       _rejectColocationRequestUseCase =
           rejectColocationRequestUseCase ??
           InjectionContainer.I.admin.rejectColocationRequestUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase;

  final GetColocationRequestsUseCase _getColocationRequestsUseCase;
  final ApproveColocationRequestUseCase _approveColocationRequestUseCase;
  final RejectColocationRequestUseCase _rejectColocationRequestUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;

  @override
  State<ColocationRequestsPage> createState() => _ColocationRequestsPageState();
}

class _ColocationRequestsPageState extends State<ColocationRequestsPage> {
  List<AdminStudentPublication> _requests = [];
  AdminAccessProfile? _accessProfile;
  String _selectedStatus = 'pending';
  int _currentPage = 0;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  int _totalRequests = 0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final profile = await widget._getAdminAccessProfileUseCase();
      if (!mounted) return;
      if (!_canManageColocations(profile)) {
        setState(() {
          _accessProfile = profile;
          _errorMessage = 'Acces reserve aux administrateurs actifs';
          _isLoading = false;
        });
        return;
      }
      setState(() => _accessProfile = profile);
      await _loadRequests();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  bool _canManageColocations(AdminAccessProfile profile) {
    final role = profile.adminRole.trim().toLowerCase();
    return profile.isActive && (role == 'admin' || role == 'super_admin');
  }

  bool _ensureCanManageColocations() {
    final profile = _accessProfile;
    final allowed = profile != null && _canManageColocations(profile);
    if (allowed) return true;
    showAdminError(context, 'Acces reserve aux administrateurs actifs');
    return false;
  }

  Future<void> _loadRequests() async {
    final profile = _accessProfile;
    if (profile != null && !_canManageColocations(profile)) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Acces reserve aux administrateurs actifs';
        _isLoading = false;
      });
      return;
    }

    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final result = await widget._getColocationRequestsUseCase(
        status: _selectedStatus.isEmpty ? null : _selectedStatus,
        page: _currentPage,
      );
      if (!mounted) return;
      setState(() {
        _requests = result.items;
        _totalRequests = result.total;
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

  Future<void> _approveRequest(int requestId) async {
    if (!_ensureCanManageColocations()) return;
    if (requestId <= 0) return;

    setState(() => _isSubmitting = true);
    try {
      await widget._approveColocationRequestUseCase(requestId);
      if (!mounted) return;
      showAdminSuccess(context, 'Publication etudiante approuvee');
      await _loadRequests();
    } catch (e) {
      if (!mounted) return;
      showAdminError(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _rejectRequest(int requestId) async {
    if (!_ensureCanManageColocations()) return;
    if (requestId <= 0) return;

    final reason = await _askRejectReason();
    if (reason == null || reason.trim().isEmpty) return;

    setState(() => _isSubmitting = true);
    try {
      await widget._rejectColocationRequestUseCase(requestId, reason: reason);
      if (!mounted) return;
      showAdminSuccess(context, 'Publication etudiante refusee');
      await _loadRequests();
    } catch (e) {
      if (!mounted) return;
      showAdminError(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<String?> _askRejectReason() async {
    const predefinedReasons = <String>[
      'Informations incomplètes',
      'Description non conforme',
      'Contenu inapproprié',
      'Budget ou ville incohérents',
      'Annonce dupliquée',
      'Autre (écrire un motif)',
    ];
    final controller = TextEditingController();
    String? selectedReason = predefinedReasons.first;
    String? errorText;

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setLocalState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          contentPadding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          title: const Text('Motif de refus'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Choisissez une cause ou écrivez un motif personnalisé.',
                style: TextStyle(
                  color: AppColors.hexFF64748B,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedReason,
                decoration: const InputDecoration(
                  labelText: 'Cause',
                  filled: true,
                  fillColor: AppColors.hexFFF8FAFE,
                  border: OutlineInputBorder(),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: AppColors.hexFFE2E8F0),
                  ),
                ),
                items: predefinedReasons
                    .map(
                      (reason) => DropdownMenuItem<String>(
                        value: reason,
                        child: Text(reason),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setLocalState(() {
                    selectedReason = value;
                    errorText = null;
                  });
                },
              ),
              if (selectedReason == 'Autre (écrire un motif)') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Ecrivez le motif personnalisé...',
                    filled: true,
                    fillColor: AppColors.hexFFF8FAFE,
                    border: OutlineInputBorder(),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: AppColors.hexFFE2E8F0),
                    ),
                  ),
                ),
              ],
              if (errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorText!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.hexFF2563EB,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                final isOther = selectedReason == 'Autre (écrire un motif)';
                final custom = controller.text.trim();
                final finalReason = isOther ? custom : (selectedReason ?? '');

                if (finalReason.isEmpty) {
                  setLocalState(() {
                    errorText = isOther
                        ? 'Merci d\'écrire le motif.'
                        : 'Merci de sélectionner une cause.';
                  });
                  return;
                }

                Navigator.pop(ctx, finalReason);
              },
              child: const Text('Refuser'),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
      case 'accepted':
      case 'approved':
        return AppColors.hexFF16A34A;
      case 'rejected':
      case 'cancelled':
        return AppColors.hexFFDC2626;
      default:
        return AppColors.hexFFF59E0B;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'active':
      case 'accepted':
      case 'approved':
        return 'Approuvee';
      case 'rejected':
        return 'Refusee';
      case 'cancelled':
        return 'Annulee';
      default:
        return 'En attente';
    }
  }

  String _requesterName(AdminStudentPublication request) {
    return request.studentName.trim().isEmpty
        ? 'Etudiant'
        : request.studentName;
  }

  String _subtitle(AdminStudentPublication request) {
    final city = request.city.trim();
    final wilaya = request.wilaya.trim();
    final logementType = request.logementType.trim();

    final values = [
      if (city.isNotEmpty) city,
      if (wilaya.isNotEmpty) wilaya,
      if (logementType.isNotEmpty) logementType,
    ];

    if (values.isNotEmpty) {
      return values.join(' - ');
    }

    return 'Annonce colocation';
  }

  String _budgetLabel(AdminStudentPublication request) {
    final budget = request.budget;
    if (budget <= 0) return '-';
    return '${budget.toStringAsFixed(budget % 1 == 0 ? 0 : 1)} TND';
  }

  @override
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalRequests / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: AppColors.hexFFF4F6FB,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        surfaceTintColor: AppColors.white,
        title: const Text(
          'Gestion des colocations',
          style: AppTextStyles.style(
            fontWeight: FontWeight.w700,
            color: AppColors.hexFF1E293B,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.hexFF1E293B),
        actions: [
          IconButton(
            onPressed: _isSubmitting ? null : _loadRequests,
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
            child: DropdownButtonFormField<String>(
              initialValue: _selectedStatus,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.hexFFF8FAFE,
                border: OutlineInputBorder(
                  borderRadius: AppRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.hexFFE2E8F0),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.hexFFE2E8F0),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'pending', child: Text('En attente')),
                DropdownMenuItem(value: '', child: Text('Tous les statuts')),
                DropdownMenuItem(value: 'active', child: Text('Approuvees')),
                DropdownMenuItem(value: 'rejected', child: Text('Refusees')),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedStatus = value ?? 'pending';
                  _currentPage = 0;
                });
                _loadRequests();
              },
            ),
          ),
          if (_errorMessage != null) buildAdminInlineError(_errorMessage!),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _requests.isEmpty
                ? const Center(
                    child: Text(
                      'Aucune publication de colocation',
                      style: AppTextStyles.style(color: AppColors.hexFF64748B),
                    ),
                  )
                : ListView.separated(
                    padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 18),
                    itemCount: _requests.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) {
                      final request = _requests[idx];
                      final status = request.status;
                      final requestId = request.id;
                      final isPending = request.isPending;
                      final description = request.description;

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
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _requesterName(request),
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
                                    _subtitle(request),
                                    style: const AppTextStyles.style(
                                      color: AppColors.hexFF64748B,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Budget: ${_budgetLabel(request)}',
                                    style: const AppTextStyles.style(
                                      color: AppColors.hexFF64748B,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (description.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const AppTextStyles.style(
                                        color: AppColors.hexFF334155,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  if (isPending)
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed:
                                                _isSubmitting || requestId <= 0
                                                ? null
                                                : () =>
                                                      _rejectRequest(requestId),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  AppColors.hexFFB91C1C,
                                              side: const BorderSide(
                                                color: AppColors.hexFFFCA5A5,
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Refuser'),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed:
                                                _isSubmitting || requestId <= 0
                                                ? null
                                                : () => _approveRequest(
                                                    requestId,
                                                  ),
                                            icon: const Icon(
                                              Icons.check_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Approuver'),
                                          ),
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
                          _loadRequests();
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
                          _loadRequests();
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
}
