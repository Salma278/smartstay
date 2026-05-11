/*
 * Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran admin: gere les interactions utilisateur et affiche les donnees metier.
import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/entities/admin_student_publication.dart';
import 'package:smartstay/admin/domain/usecases/approve_colocation_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_colocation_post_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_colocation_requests_usecase.dart';
import 'package:smartstay/admin/domain/usecases/reject_colocation_request_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_colocation_post_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';

// Widget page: point d'entree de cet ecran admin.
class ColocationRequestsPage extends StatefulWidget {
  ColocationRequestsPage({
    super.key,
    GetColocationRequestsUseCase? getColocationRequestsUseCase,
    ApproveColocationRequestUseCase? approveColocationRequestUseCase,
    RejectColocationRequestUseCase? rejectColocationRequestUseCase,
    UpdateAdminColocationPostUseCase? updateAdminColocationPostUseCase,
    DeleteAdminColocationPostUseCase? deleteAdminColocationPostUseCase,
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
       _updateAdminColocationPostUseCase =
           updateAdminColocationPostUseCase ??
           InjectionContainer.I.admin.updateAdminColocationPostUseCase,
       _deleteAdminColocationPostUseCase =
           deleteAdminColocationPostUseCase ??
           InjectionContainer.I.admin.deleteAdminColocationPostUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase;

  final GetColocationRequestsUseCase _getColocationRequestsUseCase;
  final ApproveColocationRequestUseCase _approveColocationRequestUseCase;
  final RejectColocationRequestUseCase _rejectColocationRequestUseCase;
  final UpdateAdminColocationPostUseCase _updateAdminColocationPostUseCase;
  final DeleteAdminColocationPostUseCase _deleteAdminColocationPostUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;

  @override
  State<ColocationRequestsPage> createState() => _ColocationRequestsPageState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _ColocationRequestsPageState extends State<ColocationRequestsPage> {
  List<AdminStudentPublication> _requests = [];
  AdminAccessProfile? _accessProfile;
  String _selectedStatus = 'pending';
  int _currentPage = 0;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  int _totalRequests = 0;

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

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _canManageColocations(AdminAccessProfile profile) {
    final role = profile.adminRole.trim().toLowerCase();
    return profile.isActive && (role == 'admin' || role == 'super_admin');
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanManageColocations() {
    final profile = _accessProfile;
    final allowed = profile != null && _canManageColocations(profile);
    if (allowed) return true;
    showAdminError(context, 'Acces reserve aux administrateurs actifs');
    return false;
  }

  // Recupere les donnees depuis le backend puis met a jour l'etat de l'interface.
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

  // Valide l'element selectionne, puis actualise la liste.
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

  // Refuse l'element selectionne avec un motif, puis actualise la liste.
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

  Future<void> _editPost(AdminStudentPublication request) async {
    if (!_ensureCanManageColocations()) return;
    if (request.id <= 0) return;

    final formKey = GlobalKey<FormState>();
    final wilayaCtrl = TextEditingController(text: request.wilaya);
    final cityCtrl = TextEditingController(text: request.city);
    final budgetCtrl = TextEditingController(
      text: request.budget.toStringAsFixed(request.budget % 1 == 0 ? 0 : 1),
    );
    final descriptionCtrl = TextEditingController(text: request.description);
    var logementType = request.logementType.trim().toLowerCase();
    if (![
      'studio',
      'appartement',
      'colocation',
      'chambre',
    ].contains(logementType)) {
      logementType = 'colocation';
    }
    var gender = request.gender.trim().isEmpty
        ? 'mixed'
        : request.gender.trim();
    if (!['male', 'female', 'mixed'].contains(gender)) {
      gender = 'mixed';
    }
    var lifestyle = request.lifestyle.trim().isEmpty
        ? 'calme'
        : request.lifestyle.trim();
    if (!['calme', 'sociable', 'fetard'].contains(lifestyle)) {
      lifestyle = 'calme';
    }
    var smoker = request.smoker;

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Modifier colocation'),
          content: Form(
            key: formKey,
            child: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: wilayaCtrl,
                      decoration: const InputDecoration(labelText: 'Wilaya'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: cityCtrl,
                      decoration: const InputDecoration(labelText: 'Ville'),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Ville obligatoire'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: budgetCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Budget'),
                      validator: (value) {
                        final parsed = double.tryParse((value ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Budget invalide';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: logementType,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items: const [
                        DropdownMenuItem(
                          value: 'studio',
                          child: Text('Studio'),
                        ),
                        DropdownMenuItem(
                          value: 'appartement',
                          child: Text('Appartement'),
                        ),
                        DropdownMenuItem(
                          value: 'colocation',
                          child: Text('Colocation'),
                        ),
                        DropdownMenuItem(
                          value: 'chambre',
                          child: Text('Chambre'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => logementType = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: gender,
                      decoration: const InputDecoration(labelText: 'Sexe'),
                      items: const [
                        DropdownMenuItem(value: 'male', child: Text('Homme')),
                        DropdownMenuItem(value: 'female', child: Text('Femme')),
                        DropdownMenuItem(value: 'mixed', child: Text('Mixte')),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => gender = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: lifestyle,
                      decoration: const InputDecoration(
                        labelText: 'Style de vie',
                      ),
                      items: const [
                        DropdownMenuItem(value: 'calme', child: Text('Calme')),
                        DropdownMenuItem(
                          value: 'sociable',
                          child: Text('Sociable'),
                        ),
                        DropdownMenuItem(
                          value: 'fetard',
                          child: Text('Fêtard'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => lifestyle = value);
                      },
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Fumeur'),
                      value: smoker,
                      onChanged: (value) =>
                          setDialogState(() => smoker = value),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: descriptionCtrl,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Description obligatoire'
                          : null,
                    ),
                  ],
                ),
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

    final wilaya = wilayaCtrl.text.trim();
    final city = cityCtrl.text.trim();
    final budget = budgetCtrl.text.trim();
    final description = descriptionCtrl.text.trim();

    wilayaCtrl.dispose();
    cityCtrl.dispose();
    budgetCtrl.dispose();
    descriptionCtrl.dispose();

    if (shouldSave != true || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await widget._updateAdminColocationPostUseCase(request.id, {
        'wilaya': wilaya,
        'city': city,
        'budget': budget,
        'logementType': logementType,
        'description': description,
        'preferences': {
          'gender': gender,
          'smoker': smoker,
          'lifestyle': lifestyle,
        },
      });
      if (!mounted) return;
      showAdminSuccess(context, 'Publication colocation modifiee');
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

  Future<void> _deletePost(AdminStudentPublication request) async {
    if (!_ensureCanManageColocations()) return;
    if (request.id <= 0) return;

    final reason = await _askDeleteReason();
    if (reason == null || reason.trim().isEmpty) return;

    setState(() => _isSubmitting = true);
    try {
      await widget._deleteAdminColocationPostUseCase(
        request.id,
        reason: reason,
      );
      if (!mounted) return;
      showAdminSuccess(context, 'Publication colocation supprimee');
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

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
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

  Future<String?> _askDeleteReason() async {
    const predefinedReasons = <String>[
      'Annonce non conforme',
      'Informations fausses',
      'Contenu inapproprié',
      'Doublon',
      'Demande du propriétaire',
      'Autre (écrire un motif)',
    ];
    final controller = TextEditingController();
    String? selectedReason = predefinedReasons.first;
    String? errorText;

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setLocalState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          contentPadding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          title: const Text('Motif de suppression'),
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
                    hintText: 'Ecrivez le motif de suppression...',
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
                backgroundColor: AppColors.hexFFDC2626,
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
              child: const Text('Supprimer'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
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

  // Execute cette etape metier puis retourne le resultat attendu.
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

  // Execute cette etape metier puis retourne le resultat attendu.
  String _requesterName(AdminStudentPublication request) {
    return request.studentName.trim().isEmpty
        ? 'Etudiant'
        : request.studentName;
  }

  // Execute cette etape metier puis retourne le resultat attendu.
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

  // Execute cette etape metier puis retourne le resultat attendu.
  String _budgetLabel(AdminStudentPublication request) {
    final budget = request.budget;
    if (budget <= 0) return '-';
    return '${budget.toStringAsFixed(budget % 1 == 0 ? 0 : 1)} TND';
  }

  String _actionLabel(AdminPublicationModerationAction action) {
    switch (action) {
      case AdminPublicationModerationAction.update:
        return 'Modification';
      case AdminPublicationModerationAction.delete:
        return 'Suppression';
      case AdminPublicationModerationAction.create:
        return 'Création';
    }
  }

  Color _actionColor(AdminPublicationModerationAction action) {
    switch (action) {
      case AdminPublicationModerationAction.update:
        return AppColors.hexFF2563EB;
      case AdminPublicationModerationAction.delete:
        return AppColors.hexFFDC2626;
      case AdminPublicationModerationAction.create:
        return AppColors.hexFF16A34A;
    }
  }

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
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
                                  if (isPending ||
                                      request.moderationAction !=
                                          AdminPublicationModerationAction
                                              .create) ...[
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Container(
                                        padding:
                                            const AppSpacingInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                        decoration: BoxDecoration(
                                          color: _actionColor(
                                            request.moderationAction,
                                          ),
                                          borderRadius: AppRadius.circular(999),
                                        ),
                                        child: Text(
                                          _actionLabel(
                                            request.moderationAction,
                                          ),
                                          style: const AppTextStyles.style(
                                            color: AppColors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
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
                                  if (!isPending &&
                                      status.trim().toLowerCase() == 'active')
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed:
                                                _isSubmitting || requestId <= 0
                                                ? null
                                                : () => _editPost(request),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 18,
                                            ),
                                            label: const Text('Modifier'),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed:
                                                _isSubmitting || requestId <= 0
                                                ? null
                                                : () => _deletePost(request),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  AppColors.hexFFB91C1C,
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
