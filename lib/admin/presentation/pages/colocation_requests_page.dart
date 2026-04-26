import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_admin_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_colocation_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_colocation_requests_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/constants/app_color.dart';

class ColocationRequestsPage extends StatefulWidget {
  ColocationRequestsPage({
    super.key,
    GetColocationRequestsUseCase? getColocationRequestsUseCase,
    DeleteColocationRequestUseCase? deleteColocationRequestUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
    CanManageAdminUseCase? canManageAdminUseCase,
  }) : _getColocationRequestsUseCase =
           getColocationRequestsUseCase ??
           InjectionContainer.I.admin.getColocationRequestsUseCase,
       _deleteColocationRequestUseCase =
           deleteColocationRequestUseCase ??
           InjectionContainer.I.admin.deleteColocationRequestUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase,
       _canManageAdminUseCase =
           canManageAdminUseCase ??
           InjectionContainer.I.admin.canManageAdminUseCase;

  final GetColocationRequestsUseCase _getColocationRequestsUseCase;
  final DeleteColocationRequestUseCase _deleteColocationRequestUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;
  final CanManageAdminUseCase _canManageAdminUseCase;

  @override
  State<ColocationRequestsPage> createState() => _ColocationRequestsPageState();
}

class _ColocationRequestsPageState extends State<ColocationRequestsPage> {
  List<Map<String, dynamic>> _requests = [];
  AdminAccessProfile? _accessProfile;
  String _selectedStatus = '';
  int _currentPage = 0;
  bool _isLoading = false;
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
      if (!widget._canManageAdminUseCase(profile)) {
        setState(() {
          _accessProfile = profile;
          _errorMessage = 'Acces reserve au super administrateur';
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

  bool _ensureCanManageColocations() {
    final profile = _accessProfile;
    final allowed =
        profile != null && widget._canManageAdminUseCase(profile);
    if (allowed) return true;
    showAdminError(context, 'Acces reserve au super administrateur');
    return false;
  }

  Future<void> _loadRequests() async {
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
      final result = await widget._getColocationRequestsUseCase(
        status: _selectedStatus.isEmpty ? null : _selectedStatus,
        page: _currentPage,
      );
      if (!mounted) return;
      setState(() {
        _requests = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _totalRequests = result['meta']?['pagination']?['total'] ?? 0;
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

  Future<void> _deleteRequest(int requestId) async {
    if (!_ensureCanManageColocations()) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer demande'),
        content: const Text(
          'Confirmer la suppression de cette demande de colocation ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      await widget._deleteColocationRequestUseCase(requestId);
      if (!mounted) return;
      await _loadRequests();
      if (!mounted) return;
      showAdminSuccess(context, 'Demande supprimee');
    } catch (e) {
      if (!mounted) return;
      showAdminError(
        context,
        'Erreur suppression: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'accepted':
        return AppColors.hexFF16A34A;
      case 'rejected':
      case 'cancelled':
        return AppColors.hexFFDC2626;
      default:
        return AppColors.hexFFF59E0B;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'accepted':
        return 'Acceptée';
      case 'rejected':
        return 'Rejetée';
      case 'cancelled':
        return 'Annulée';
      default:
        return 'En attente';
    }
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
            onPressed: _loadRequests,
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
                DropdownMenuItem(value: '', child: Text('Tous les statuts')),
                DropdownMenuItem(value: 'pending', child: Text('En attente')),
                DropdownMenuItem(value: 'accepted', child: Text('Acceptées')),
                DropdownMenuItem(value: 'rejected', child: Text('Rejetées')),
                DropdownMenuItem(value: 'cancelled', child: Text('Annulées')),
              ],
              onChanged: (value) {
                setState(() => _selectedStatus = value ?? '');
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
                      'Aucune demande',
                      style: AppTextStyles.style(color: AppColors.hexFF64748B),
                    ),
                  )
                : ListView.separated(
                    padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 18),
                    itemCount: _requests.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) {
                      final request = _requests[idx];
                      final status = (request['status'] ?? 'pending')
                          .toString();
                      final requester =
                          (request['requester']?['user']?['username'] ?? 'N/A')
                              .toString();
                      final receiver =
                          (request['receiver']?['user']?['username'] ?? 'N/A')
                              .toString();
                      final logement =
                          (request['logement']?['title'] ?? 'Logement')
                              .toString();
                      final budgetMin = request['budgetMin']?.toString();
                      final budgetMax = request['budgetMax']?.toString();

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
                                Icons.group_rounded,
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
                                          '$requester → $receiver',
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
                                        padding: const AppSpacingInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _statusColor(status),
                                          borderRadius: AppRadius.circular(
                                            999,
                                          ),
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
                                    'Logement: $logement',
                                    style: const AppTextStyles.style(
                                      color: AppColors.hexFF64748B,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if ((budgetMin ?? '').isNotEmpty ||
                                      (budgetMax ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      'Budget: ${budgetMin ?? '-'} à ${budgetMax ?? '-'} TND',
                                      style: const AppTextStyles.style(
                                        color: AppColors.hexFF64748B,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _deleteRequest(request['id']),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.hexFFB91C1C,
                                      side: const BorderSide(
                                        color: AppColors.hexFFFCA5A5,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Supprimer'),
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

