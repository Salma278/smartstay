import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_zone_resource_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_logements_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_logement_usecase.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/admin/widgets/delete_logement_reason_dialog.dart';
import 'package:smartstay/admin/widgets/reject_logement_dialog.dart';

class LogementsManagementPage extends StatefulWidget {
  LogementsManagementPage({
    super.key,
    this.initialModerationStatus,
    GetLogementsUseCase? getLogementsUseCase,
    DeleteLogementUseCase? deleteLogementUseCase,
    ApproveLogementUseCase? approveLogementUseCase,
    RejectLogementUseCase? rejectLogementUseCase,
    UpdateLogementUseCase? updateLogementUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
    CanManageZoneResourceUseCase? canManageZoneResourceUseCase,
  }) : _getLogementsUseCase =
           getLogementsUseCase ??
           InjectionContainer.I.admin.getLogementsUseCase,
       _deleteLogementUseCase =
           deleteLogementUseCase ??
           InjectionContainer.I.admin.deleteLogementUseCase,
       _approveLogementUseCase =
           approveLogementUseCase ??
           InjectionContainer.I.admin.approveLogementUseCase,
       _rejectLogementUseCase =
           rejectLogementUseCase ??
           InjectionContainer.I.admin.rejectLogementUseCase,
       _updateLogementUseCase =
           updateLogementUseCase ??
           InjectionContainer.I.admin.updateLogementUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase,
       _canManageZoneResourceUseCase =
           canManageZoneResourceUseCase ??
           InjectionContainer.I.admin.canManageZoneResourceUseCase;

  final GetLogementsUseCase _getLogementsUseCase;
  final DeleteLogementUseCase _deleteLogementUseCase;
  final ApproveLogementUseCase _approveLogementUseCase;
  final RejectLogementUseCase _rejectLogementUseCase;
  final UpdateLogementUseCase _updateLogementUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;
  final CanManageZoneResourceUseCase _canManageZoneResourceUseCase;
  final String? initialModerationStatus;

  @override
  State<LogementsManagementPage> createState() =>
      _LogementsManagementPageState();
}

class _LogementsManagementPageState extends State<LogementsManagementPage> {
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _logements = [];
  AdminAccessProfile? _accessProfile;
  String _selectedStatus = '';
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalLogements = 0;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.initialModerationStatus?.trim() ?? '';
    _initialize();
  }

  Future<void> _initialize() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final profile = await widget._getAdminAccessProfileUseCase();
      if (!mounted) return;
      setState(() => _accessProfile = profile);
      await _loadLogements();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  String? _resolveResourceZone(Map<String, dynamic> logement) {
    final directZone = logement['zone']?.toString().trim();
    if (directZone != null && directZone.isNotEmpty) {
      return directZone;
    }
    final owner = logement['owner'] as Map<String, dynamic>?;
    final ownerZone = owner?['owner_zone']?.toString().trim();
    if (ownerZone != null && ownerZone.isNotEmpty) {
      return ownerZone;
    }
    return _accessProfile?.adminZone;
  }

  bool _canManageLogement(Map<String, dynamic> logement) {
    final profile = _accessProfile;
    if (profile == null) {
      return false;
    }
    if (profile.isSuperAdmin) {
      return true;
    }
    return widget._canManageZoneResourceUseCase(
      accessProfile: profile,
      resourceZone: _resolveResourceZone(logement),
    );
  }

  bool _ensureCanManageLogement(Map<String, dynamic> logement) {
    if (_canManageLogement(logement)) {
      return true;
    }
    showAdminError(context, 'Acces refuse hors de votre zone');
    return false;
  }

  Future<void> _loadLogements() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final result = await widget._getLogementsUseCase(
        moderationStatus: _selectedStatus.isEmpty ? null : _selectedStatus,
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        page: _currentPage,
      );

      if (!mounted) return;
      setState(() {
        _logements = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _totalLogements = result['meta']?['pagination']?['total'] ?? 0;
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

  Future<void> _deleteLogement(int logementId) async {
    Map<String, dynamic>? logement;
    for (final item in _logements) {
      if (_parseId(item['id']) == logementId) {
        logement = item;
        break;
      }
    }
    if (logement == null || !_ensureCanManageLogement(logement)) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: const Text('Voulez-vous supprimer ce logement ?'),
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
    final reason = await showDeleteLogementReasonDialog(context);
    if (reason == null || reason.trim().isEmpty || !mounted) return;

    setState(() => _isLoading = true);

    try {
      await widget._deleteLogementUseCase(logementId, reason: reason);
      if (!mounted) return;
      await _loadLogements();
      if (!mounted) return;
      showAdminSuccess(context, 'Logement supprime avec succes');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminError(
        context,
        'Erreur suppression: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Future<void> _approveLogement(int logementId) async {
    Map<String, dynamic>? logement;
    for (final item in _logements) {
      if (_parseId(item['id']) == logementId) {
        logement = item;
        break;
      }
    }
    if (logement == null || !_ensureCanManageLogement(logement)) return;
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      await widget._approveLogementUseCase(logementId);
      if (!mounted) return;
      await _loadLogements();
      if (!mounted) return;
      showAdminSuccess(context, 'Logement approuve');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminError(
        context,
        'Erreur approbation: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Future<void> _rejectLogement(int logementId) async {
    Map<String, dynamic>? logement;
    for (final item in _logements) {
      if (_parseId(item['id']) == logementId) {
        logement = item;
        break;
      }
    }
    if (logement == null || !_ensureCanManageLogement(logement)) return;

    if (!mounted) return;

    final reason = await showRejectLogementDialog(context);

    if (reason == null) return;
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      await widget._rejectLogementUseCase(logementId, reason: reason);
      if (!mounted) return;
      await _loadLogements();
      if (!mounted) return;
      showAdminSuccess(context, 'Logement refuse avec succes');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminError(
        context,
        'Erreur rejet: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Future<void> _editLogement(Map<String, dynamic> logement) async {
    if (!_ensureCanManageLogement(logement)) return;

    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController(
      text: (logement['title'] ?? '').toString(),
    );
    final cityCtrl = TextEditingController(
      text: (logement['city'] ?? '').toString(),
    );
    final priceCtrl = TextEditingController(
      text: (logement['price'] ?? '').toString(),
    );
    final descriptionCtrl = TextEditingController(
      text: (logement['description'] ?? '').toString(),
    );
    String details = (logement['details'] ?? 'appartement')
        .toString()
        .toLowerCase();
    if (!['studio', 'appartement', 'colocation'].contains(details)) {
      details = 'appartement';
    }

    final shouldSave = await showDialog<bool>(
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
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Titre requis' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'Ville'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Ville requise' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: priceCtrl,
                    decoration: const InputDecoration(labelText: 'Prix'),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) {
                        return 'Prix requis';
                      }
                      if (double.tryParse(value) == null) {
                        return 'Prix invalide';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: details,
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
                      setDialogState(() => details = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: descriptionCtrl,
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
            FilledButton(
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

    if (shouldSave != true || !mounted) return;
    setState(() => _isLoading = true);

    try {
      await widget._updateLogementUseCase(logement['id'], {
        'title': titleCtrl.text.trim(),
        'city': cityCtrl.text.trim(),
        'price': double.parse(priceCtrl.text.trim()),
        'details': details,
        'description': descriptionCtrl.text.trim(),
      });
      if (!mounted) return;
      await _loadLogements();
      if (!mounted) return;
      showAdminSuccess(context, 'Logement modifie avec succes');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminError(
        context,
        'Erreur modification: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'approved':
        return 'Approuvé';
      case 'rejected':
        return 'Rejeté';
      default:
        return 'En attente';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return AppColors.hexFF2E7D32;
      case 'rejected':
        return AppColors.hexFFD32F2F;
      default:
        return AppColors.hexFFF59E0B;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalLogements / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: AppColors.hexFFF4F6FB,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        surfaceTintColor: AppColors.white,
        title: const Text(
          'Gestion des logements',
          style: AppTextStyles.style(
            fontWeight: FontWeight.w700,
            color: AppColors.hexFF1E293B,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.hexFF1E293B),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loadLogements,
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
                  onChanged: (_) => _loadLogements(),
                  decoration: InputDecoration(
                    hintText: 'Rechercher par titre, ville ou description...',
                    prefixIcon: const Icon(Icons.search_rounded),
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
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _selectedStatus.isEmpty ? '' : _selectedStatus,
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
                    DropdownMenuItem(
                      value: '',
                      child: Text('Tous les statuts'),
                    ),
                    DropdownMenuItem(
                      value: 'pending',
                      child: Text('En attente'),
                    ),
                    DropdownMenuItem(
                      value: 'approved',
                      child: Text('Approuvés'),
                    ),
                    DropdownMenuItem(value: 'rejected', child: Text('Rejetés')),
                  ],
                  onChanged: (value) {
                    setState(() => _selectedStatus = value ?? '');
                    _loadLogements();
                  },
                ),
              ],
            ),
          ),
          if (_errorMessage != null) buildAdminInlineError(_errorMessage!),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _logements.isEmpty
                ? const Center(
                    child: Text(
                      'Aucun logement trouvé',
                      style: AppTextStyles.style(color: AppColors.hexFF64748B, fontSize: 16),
                    ),
                  )
                : ListView.separated(
                    padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 18),
                    itemCount: _logements.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) {
                      final logement = _logements[idx];
                      final status = (logement['moderationStatus'] ?? 'pending')
                          .toString();
                      final statusColor = _statusColor(status);
                      final title = (logement['title'] ?? 'Logement')
                          .toString();
                      final city = (logement['city'] ?? 'Ville inconnue')
                          .toString();
                      final price = logement['price']?.toString() ?? '-';
                      final type = (logement['details'] ?? 'logement')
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
                                color: AppColors.hexFFEAF0FF,
                                borderRadius: AppRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.home_rounded,
                                color: AppColors.primary,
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
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.hexFF1E293B,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const AppSpacingInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusColor,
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
                                    '$city • $type • $price TND',
                                    style: const AppTextStyles.style(
                                      color: AppColors.hexFF64748B,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: _isLoading
                                            ? null
                                            : () => _editLogement(logement),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Modifier'),
                                      ),
                                      if (status == 'pending')
                                        FilledButton.icon(
                                          onPressed: _isLoading
                                              ? null
                                              : () => _approveLogement(
                                                    logement['id'],
                                                  ),
                                          icon: const Icon(
                                            Icons.check_rounded,
                                            size: 18,
                                          ),
                                          label: const Text('Approuver'),
                                        ),
                                      if (status == 'pending')
                                        FilledButton.tonalIcon(
                                          onPressed: _isLoading
                                              ? null
                                              : () => _rejectLogement(
                                                    logement['id'],
                                                  ),
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                          ),
                                          label: const Text('Refuser'),
                                        ),
                                      OutlinedButton.icon(
                                        onPressed: _isLoading
                                            ? null
                                            : () => _deleteLogement(
                                                  logement['id'],
                                                ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(
                                            0xFFB91C1C,
                                          ),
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
                          _loadLogements();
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
                          _loadLogements();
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

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }
}

  int _parseId(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
