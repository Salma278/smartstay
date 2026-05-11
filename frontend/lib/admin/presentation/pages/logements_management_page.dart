/*
 *  Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran admin: gere les interactions utilisateur et affiche les donnees metier.
import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_delete_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/approve_logement_update_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_zone_resource_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_logements_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_logement_delete_requests_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_logement_update_requests_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_delete_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_logement_update_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_logement_usecase.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/admin/widgets/delete_logement_reason_dialog.dart';
import 'package:smartstay/admin/widgets/reject_logement_dialog.dart';

// Widget page: point d'entree de cet ecran admin.
class LogementsManagementPage extends StatefulWidget {
  LogementsManagementPage({
    super.key,
    this.initialModerationStatus,
    GetLogementsUseCase? getLogementsUseCase,
    GetLogementUpdateRequestsUseCase? getLogementUpdateRequestsUseCase,
    GetLogementDeleteRequestsUseCase? getLogementDeleteRequestsUseCase,
    DeleteLogementUseCase? deleteLogementUseCase,
    ApproveLogementUseCase? approveLogementUseCase,
    RejectLogementUseCase? rejectLogementUseCase,
    ApproveLogementDeleteRequestUseCase? approveLogementDeleteRequestUseCase,
    ApproveLogementUpdateRequestUseCase? approveLogementUpdateRequestUseCase,
    RejectLogementDeleteRequestUseCase? rejectLogementDeleteRequestUseCase,
    RejectLogementUpdateRequestUseCase? rejectLogementUpdateRequestUseCase,
    UpdateLogementUseCase? updateLogementUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
    CanManageZoneResourceUseCase? canManageZoneResourceUseCase,
  }) : _getLogementsUseCase =
           getLogementsUseCase ??
           InjectionContainer.I.admin.getLogementsUseCase,
       _getLogementUpdateRequestsUseCase =
           getLogementUpdateRequestsUseCase ??
           InjectionContainer.I.admin.getLogementUpdateRequestsUseCase,
       _getLogementDeleteRequestsUseCase =
           getLogementDeleteRequestsUseCase ??
           InjectionContainer.I.admin.getLogementDeleteRequestsUseCase,
       _deleteLogementUseCase =
           deleteLogementUseCase ??
           InjectionContainer.I.admin.deleteLogementUseCase,
       _approveLogementUseCase =
           approveLogementUseCase ??
           InjectionContainer.I.admin.approveLogementUseCase,
       _rejectLogementUseCase =
           rejectLogementUseCase ??
           InjectionContainer.I.admin.rejectLogementUseCase,
       _approveLogementUpdateRequestUseCase =
           approveLogementUpdateRequestUseCase ??
           InjectionContainer.I.admin.approveLogementUpdateRequestUseCase,
       _approveLogementDeleteRequestUseCase =
           approveLogementDeleteRequestUseCase ??
           InjectionContainer.I.admin.approveLogementDeleteRequestUseCase,
       _rejectLogementUpdateRequestUseCase =
           rejectLogementUpdateRequestUseCase ??
           InjectionContainer.I.admin.rejectLogementUpdateRequestUseCase,
       _rejectLogementDeleteRequestUseCase =
           rejectLogementDeleteRequestUseCase ??
           InjectionContainer.I.admin.rejectLogementDeleteRequestUseCase,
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
  final GetLogementUpdateRequestsUseCase _getLogementUpdateRequestsUseCase;
  final GetLogementDeleteRequestsUseCase _getLogementDeleteRequestsUseCase;
  final DeleteLogementUseCase _deleteLogementUseCase;
  final ApproveLogementUseCase _approveLogementUseCase;
  final RejectLogementUseCase _rejectLogementUseCase;
  final ApproveLogementDeleteRequestUseCase
  _approveLogementDeleteRequestUseCase;
  final ApproveLogementUpdateRequestUseCase
  _approveLogementUpdateRequestUseCase;
  final RejectLogementDeleteRequestUseCase _rejectLogementDeleteRequestUseCase;
  final RejectLogementUpdateRequestUseCase _rejectLogementUpdateRequestUseCase;
  final UpdateLogementUseCase _updateLogementUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;
  final CanManageZoneResourceUseCase _canManageZoneResourceUseCase;
  final String? initialModerationStatus;

  @override
  State<LogementsManagementPage> createState() =>
      _LogementsManagementPageState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _LogementsManagementPageState extends State<LogementsManagementPage> {
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _logements = [];
  List<Map<String, dynamic>> _pendingUpdateRequests = [];
  List<Map<String, dynamic>> _pendingDeleteRequests = [];
  AdminAccessProfile? _accessProfile;
  String _selectedStatus = '';
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalLogements = 0;

  // Demarre la page: charge le contexte initial (profil, droits, puis donnees).
  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.initialModerationStatus?.trim() ?? '';
    _initialize();
  }

  // Verifie les droits d'acces puis lance le premier chargement des donnees.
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

  // Execute cette etape metier puis retourne le resultat attendu.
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

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanManageLogement(Map<String, dynamic> logement) {
    if (_canManageLogement(logement)) {
      return true;
    }
    showAdminError(context, 'Acces refuse hors de votre zone');
    return false;
  }

  // Recupere les donnees depuis le backend puis met a jour l'etat de l'interface.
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
      final updatesResult = await widget._getLogementUpdateRequestsUseCase(
        status: 'pending',
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        page: 0,
        pageSize: 50,
      );
      final deletesResult = await widget._getLogementDeleteRequestsUseCase(
        status: 'pending',
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        page: 0,
        pageSize: 50,
      );

      if (!mounted) return;
      setState(() {
        _logements = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _pendingUpdateRequests = List<Map<String, dynamic>>.from(
          updatesResult['data'] ?? [],
        );
        _pendingDeleteRequests = List<Map<String, dynamic>>.from(
          deletesResult['data'] ?? [],
        );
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

  // Supprime l'element cible apres verification, puis rafraichit les donnees.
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

  // Valide l'element selectionne, puis actualise la liste.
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

  // Refuse l'element selectionne avec un motif, puis actualise la liste.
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

  String? _extractRequestZone(Map<String, dynamic> request) {
    final direct = request['zone']?.toString().trim();
    if (direct != null && direct.isNotEmpty) return direct;
    final logement = request['logement'] as Map<String, dynamic>? ?? const {};
    final logementZone = logement['zone']?.toString().trim();
    if (logementZone != null && logementZone.isNotEmpty) return logementZone;
    return _accessProfile?.adminZone;
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _canManageUpdateRequest(Map<String, dynamic> request) {
    final profile = _accessProfile;
    if (profile == null) return false;
    if (profile.isSuperAdmin) return true;
    return widget._canManageZoneResourceUseCase(
      accessProfile: profile,
      resourceZone: _extractRequestZone(request),
    );
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanManageUpdateRequest(Map<String, dynamic> request) {
    if (_canManageUpdateRequest(request)) return true;
    showAdminError(context, 'Acces refuse hors de votre zone');
    return false;
  }

  // Valide l'element selectionne, puis actualise la liste.
  Future<void> _approveUpdateRequest(Map<String, dynamic> request) async {
    if (!_ensureCanManageUpdateRequest(request)) return;
    final requestId = _parseId(request['id']);
    if (requestId <= 0) return;
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      await widget._approveLogementUpdateRequestUseCase(requestId);
      if (!mounted) return;
      await _loadLogements();
      if (!mounted) return;
      showAdminSuccess(context, 'Modification approuvee');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminError(
        context,
        'Erreur approbation: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // Refuse l'element selectionne avec un motif, puis actualise la liste.
  Future<void> _rejectUpdateRequest(Map<String, dynamic> request) async {
    if (!_ensureCanManageUpdateRequest(request)) return;
    final requestId = _parseId(request['id']);
    if (requestId <= 0) return;

    final reasonCtrl = TextEditingController();
    final shouldReject = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Refuser la modification'),
        content: TextField(
          controller: reasonCtrl,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Motif du refus...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Refuser'),
          ),
        ],
      ),
    );

    final reason = reasonCtrl.text.trim();
    if (shouldReject != true || reason.isEmpty || !mounted) return;
    setState(() => _isLoading = true);
    try {
      await widget._rejectLogementUpdateRequestUseCase(
        requestId,
        reason: reason,
      );
      if (!mounted) return;
      await _loadLogements();
      if (!mounted) return;
      showAdminSuccess(context, 'Modification refusee');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminError(
        context,
        'Erreur refus: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // Valide l'element selectionne, puis actualise la liste.
  Future<void> _approveDeleteRequest(Map<String, dynamic> request) async {
    if (!_ensureCanManageUpdateRequest(request)) return;
    final requestId = _parseId(request['id']);
    if (requestId <= 0) return;
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      await widget._approveLogementDeleteRequestUseCase(requestId);
      if (!mounted) return;
      await _loadLogements();
      if (!mounted) return;
      showAdminSuccess(context, 'Suppression approuvee');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminError(
        context,
        'Erreur approbation suppression: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // Refuse l'element selectionne avec un motif, puis actualise la liste.
  Future<void> _rejectDeleteRequest(Map<String, dynamic> request) async {
    if (!_ensureCanManageUpdateRequest(request)) return;
    final requestId = _parseId(request['id']);
    if (requestId <= 0) return;

    final reasonCtrl = TextEditingController();
    final shouldReject = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Refuser la suppression'),
        content: TextField(
          controller: reasonCtrl,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Motif du refus...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Refuser'),
          ),
        ],
      ),
    );

    final reason = reasonCtrl.text.trim();
    if (shouldReject != true || reason.isEmpty || !mounted) return;
    setState(() => _isLoading = true);
    try {
      await widget._rejectLogementDeleteRequestUseCase(
        requestId,
        reason: reason,
      );
      if (!mounted) return;
      await _loadLogements();
      if (!mounted) return;
      showAdminSuccess(context, 'Suppression refusee');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAdminError(
        context,
        'Erreur refus suppression: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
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

  // Execute cette etape metier puis retourne le resultat attendu.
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

  // Execute cette etape metier puis retourne le resultat attendu.
  String _deleteReasonLabel(String reason) {
    switch (reason) {
      case 'no_longer_renting':
        return 'Je ne veux plus louer ce logement';
      case 'price_changed':
        return 'Prix incorrect ou changement';
      case 'already_occupied':
        return 'Logement deja occupe';
      case 'publication_issue':
        return 'Probleme avec la publication';
      case 'recreate_listing':
        return 'Je veux recreer une nouvelle annonce';
      case 'other':
        return 'Autre';
      default:
        return reason;
    }
  }

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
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
                  initialValue: _selectedStatus.isEmpty ? '' : _selectedStatus,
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
          Container(
            width: double.infinity,
            margin: const AppSpacingInsets.fromLTRB(16, 12, 16, 0),
            padding: const AppSpacingInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.circular(16),
              border: Border.all(color: AppColors.hexFFE7ECF3),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Modifications en attente',
                  style: AppTextStyles.style(
                    color: AppColors.hexFF1E293B,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (_pendingUpdateRequests.isEmpty)
                  const Text(
                    'Aucune demande de modification en attente',
                    style: AppTextStyles.style(color: AppColors.hexFF64748B),
                  )
                else
                  ..._pendingUpdateRequests.map((request) {
                    final canManageRequest = _canManageUpdateRequest(request);
                    final logement =
                        request['logement'] as Map<String, dynamic>? ??
                        const {};
                    final changes =
                        request['changes'] as Map<String, dynamic>? ?? const {};
                    final oldTitle =
                        logement['title']?.toString() ?? 'Sans titre';
                    final newTitle =
                        changes['title']?.toString().trim().isNotEmpty == true
                        ? changes['title'].toString()
                        : oldTitle;
                    final oldPrice = logement['price']?.toString() ?? '-';
                    final newPrice =
                        changes['price']?.toString().trim().isNotEmpty == true
                        ? changes['price'].toString()
                        : oldPrice;
                    final oldImageRaw =
                        ((logement['images'] as List<dynamic>? ?? const [])
                                    .isNotEmpty
                                ? (logement['images'] as List<dynamic>).first
                                      as Map<String, dynamic>?
                                : null)?['url']
                            ?.toString() ??
                        '';
                    final newImageRaw =
                        request['newImage']?['url']?.toString() ??
                        changes['imageUrl']?.toString() ??
                        '';
                    final oldImage = oldImageRaw.startsWith('http')
                        ? oldImageRaw
                        : oldImageRaw.isEmpty
                        ? ''
                        : '${AppSetting.baseUrl}${oldImageRaw.startsWith('/') ? '' : '/'}$oldImageRaw';
                    final newImage = newImageRaw.startsWith('http')
                        ? newImageRaw
                        : newImageRaw.isEmpty
                        ? ''
                        : '${AppSetting.baseUrl}${newImageRaw.startsWith('/') ? '' : '/'}$newImageRaw';

                    return Container(
                      margin: const AppSpacingInsets.only(bottom: 10),
                      padding: const AppSpacingInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.hexFFF8FAFE,
                        borderRadius: AppRadius.circular(12),
                        border: Border.all(color: AppColors.hexFFE2E8F0),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${oldTitle.isEmpty ? 'Logement' : oldTitle} • ${logement['city'] ?? '-'}',
                            style: const AppTextStyles.style(
                              color: AppColors.hexFF1E293B,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text('Titre: $oldTitle  ->  $newTitle'),
                          const SizedBox(height: 4),
                          Text('Prix: $oldPrice  ->  $newPrice'),
                          if (oldImage.isNotEmpty || newImage.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _RequestImagePreview(
                                    label: 'Ancienne image',
                                    imageUrl: oldImage,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _RequestImagePreview(
                                    label: 'Nouvelle image',
                                    imageUrl: newImage,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (canManageRequest) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.icon(
                                  onPressed: _isLoading
                                      ? null
                                      : () => _approveUpdateRequest(request),
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Approuver'),
                                ),
                                FilledButton.tonalIcon(
                                  onPressed: _isLoading
                                      ? null
                                      : () => _rejectUpdateRequest(request),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Refuser'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            margin: const AppSpacingInsets.fromLTRB(16, 12, 16, 0),
            padding: const AppSpacingInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: AppRadius.circular(16),
              border: Border.all(color: AppColors.hexFFE7ECF3),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Suppressions en attente',
                  style: AppTextStyles.style(
                    color: AppColors.hexFF1E293B,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (_pendingDeleteRequests.isEmpty)
                  const Text(
                    'Aucune demande de suppression en attente',
                    style: AppTextStyles.style(color: AppColors.hexFF64748B),
                  )
                else
                  ..._pendingDeleteRequests.map((request) {
                    final canManageRequest = _canManageUpdateRequest(request);
                    final logement =
                        request['logement'] as Map<String, dynamic>? ??
                        const {};
                    final reason = _deleteReasonLabel(
                      (request['reason'] ?? '').toString(),
                    );
                    final customReason = (request['customReason'] ?? '')
                        .toString()
                        .trim();

                    return Container(
                      margin: const AppSpacingInsets.only(bottom: 10),
                      padding: const AppSpacingInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.hexFFF8FAFE,
                        borderRadius: AppRadius.circular(12),
                        border: Border.all(color: AppColors.hexFFE2E8F0),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${(logement['title'] ?? 'Logement').toString()} • ${logement['city'] ?? '-'}',
                            style: const AppTextStyles.style(
                              color: AppColors.hexFF1E293B,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text('Raison: $reason'),
                          if (customReason.isNotEmpty)
                            Text('Autre: $customReason'),
                          if (canManageRequest) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.icon(
                                  onPressed: _isLoading
                                      ? null
                                      : () => _approveDeleteRequest(request),
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Approuver'),
                                ),
                                FilledButton.tonalIcon(
                                  onPressed: _isLoading
                                      ? null
                                      : () => _rejectDeleteRequest(request),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Refuser'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _logements.isEmpty
                ? const Center(
                    child: Text(
                      'Aucun logement trouvé',
                      style: AppTextStyles.style(
                        color: AppColors.hexFF64748B,
                        fontSize: 16,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 18),
                    itemCount: _logements.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) {
                      final logement = _logements[idx];
                      final canManageLogement = _canManageLogement(logement);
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
                                        padding:
                                            const AppSpacingInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                        decoration: BoxDecoration(
                                          color: statusColor,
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
                                      if (canManageLogement)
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
                                      if (canManageLogement &&
                                          status == 'pending')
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
                                      if (canManageLogement &&
                                          status == 'pending')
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
                                      if (canManageLogement)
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

  // Nettoie les controllers pour eviter les fuites memoire quand la page se ferme.
  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }
}

// Widget prive de support: factorise une partie de l'interface.
class _RequestImagePreview extends StatelessWidget {
  const _RequestImagePreview({required this.label, required this.imageUrl});

  final String label;
  final String imageUrl;

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const AppTextStyles.style(
            color: AppColors.hexFF64748B,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: AppRadius.circular(10),
          child: Container(
            height: 84,
            color: AppColors.hexFFE2E8F0,
            child: imageUrl.trim().isEmpty
                ? const Center(child: Icon(Icons.image_not_supported_outlined))
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const Center(child: Icon(Icons.broken_image_outlined)),
                  ),
          ),
        ),
      ],
    );
  }
}

int _parseId(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}
