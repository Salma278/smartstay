/*
 *  Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran admin: gere les interactions utilisateur et affiche les donnees metier.
import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/block_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_users_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_user_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_users_usecase.dart';
import 'package:smartstay/admin/domain/usecases/update_user_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';

// Widget page: point d'entree de cet ecran admin.
class UsersManagementPage extends StatefulWidget {
  UsersManagementPage({
    super.key,
    this.initialRole,
    this.initialStatus,
    GetUsersUseCase? getUsersUseCase,
    GetUserUseCase? getUserUseCase,
    UpdateUserUseCase? updateUserUseCase,
    DeleteUserUseCase? deleteUserUseCase,
    BlockUserUseCase? blockUserUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
    CanManageUsersUseCase? canManageUsersUseCase,
  }) : _getUsersUseCase =
           getUsersUseCase ?? InjectionContainer.I.admin.getUsersUseCase,
       _getUserUseCase =
           getUserUseCase ?? InjectionContainer.I.admin.getUserUseCase,
       _updateUserUseCase =
           updateUserUseCase ?? InjectionContainer.I.admin.updateUserUseCase,
       _deleteUserUseCase =
           deleteUserUseCase ?? InjectionContainer.I.admin.deleteUserUseCase,
       _blockUserUseCase =
           blockUserUseCase ?? InjectionContainer.I.admin.blockUserUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase,
       _canManageUsersUseCase =
           canManageUsersUseCase ??
           InjectionContainer.I.admin.canManageUsersUseCase;

  final GetUsersUseCase _getUsersUseCase;
  final GetUserUseCase _getUserUseCase;
  final UpdateUserUseCase _updateUserUseCase;
  final DeleteUserUseCase _deleteUserUseCase;
  final BlockUserUseCase _blockUserUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;
  final CanManageUsersUseCase _canManageUsersUseCase;
  final String? initialRole;
  final String? initialStatus;

  @override
  State<UsersManagementPage> createState() => _UsersManagementPageState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _UsersManagementPageState extends State<UsersManagementPage> {
  final _searchCtrl = TextEditingController();
  static const List<String> _defaultActionReasons = [
    'Violation des règles SmartStay',
    'Activité suspecte détectée',
    'Informations du compte non conformes',
    'Non-respect des conditions d’utilisation',
    'Demande de l’utilisateur',
    'Autre',
  ];

  List<Map<String, dynamic>> _users = [];
  AdminAccessProfile? _accessProfile;
  String _selectedRole = '';
  String _selectedStatus = '';
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalUsers = 0;

  // Demarre la page: charge le contexte initial (profil, droits, puis donnees).
  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole?.trim() ?? '';
    _selectedStatus = widget.initialStatus?.trim() ?? '';
    _initialize();
  }

  // Verifie les droits d'acces puis lance le premier chargement des donnees.
  Future<void> _initialize() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final profile = await widget._getAdminAccessProfileUseCase();
      if (!mounted) return;
      if (!widget._canManageUsersUseCase(profile)) {
        setState(() {
          _accessProfile = profile;
          _errorMessage = 'Acces refuse a la gestion des utilisateurs';
          _isLoading = false;
        });
        return;
      }
      setState(() => _accessProfile = profile);
      await _loadUsers();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _canManageUsers() {
    final profile = _accessProfile;
    if (profile == null) return false;
    return widget._canManageUsersUseCase(profile);
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanManageUsers({bool showFeedback = true}) {
    final allowed = _canManageUsers();
    if (allowed) return true;
    if (showFeedback) {
      showAdminError(context, 'Acces refuse a la gestion des utilisateurs');
    }
    return false;
  }

  bool? get _blockedFilter {
    final isAdminRoleFilter =
        _selectedRole == 'admin' || _selectedRole == 'super_admin';
    if (_selectedStatus == 'active' && !isAdminRoleFilter) return false;
    if (_selectedStatus == 'blocked') return true;
    return null;
  }

  String? get _adminStatusFilter {
    final isAdminRoleFilter =
        _selectedRole == 'admin' || _selectedRole == 'super_admin';
    if (!isAdminRoleFilter && _selectedStatus != 'inactive') {
      return null;
    }
    if (_selectedStatus == 'active' || _selectedStatus == 'inactive') {
      return _selectedStatus;
    }
    return null;
  }

  // Recupere les donnees depuis le backend puis met a jour l'etat de l'interface.
  Future<void> _loadUsers() async {
    if (!_canManageUsers()) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Acces refuse a la gestion des utilisateurs';
      });
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final result = await widget._getUsersUseCase(
        role: _selectedRole.isEmpty ? null : _selectedRole,
        blocked: _blockedFilter,
        adminStatus: _adminStatusFilter,
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        page: _currentPage,
      );

      if (!mounted) return;
      setState(() {
        _users = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _totalUsers = result['meta']?['pagination']?['total'] ?? 0;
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
  Future<void> _showUserDetails(Map<String, dynamic> user) async {
    try {
      final result = await widget._getUserUseCase(user['id']);
      final data = (result['data'] as Map<String, dynamic>?) ?? user;
      final owner = data['owner'] as Map<String, dynamic>?;
      final etudiant = data['etudiant'] as Map<String, dynamic>?;
      final notifications = data['notifications'];

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Détails utilisateur'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _detailLine('ID', '${data['id'] ?? '-'}'),
                  _detailLine('Nom', '${data['username'] ?? '-'}'),
                  _detailLine('Email', '${data['email'] ?? '-'}'),
                  _detailLine('Rôle', '${data['user_role'] ?? '-'}'),
                  _detailLine(
                    'Statut',
                    (() {
                      final role = (data['user_role'] ?? '')
                          .toString()
                          .toLowerCase();
                      if (role == 'admin' || role == 'super_admin') {
                        return (data['admin_status'] ?? '')
                                    .toString()
                                    .toLowerCase() ==
                                'inactive'
                            ? 'Inactif'
                            : 'Actif';
                      }
                      return data['blocked'] == true ? 'Bloqué' : 'Actif';
                    })(),
                  ),
                  _detailLine(
                    'Confirmé',
                    data['confirmed'] == true ? 'Oui' : 'Non',
                  ),
                  const Divider(height: 20),
                  if (owner != null) ...[
                    const Text(
                      'Profil propriétaire',
                      style: AppTextStyles.style(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    _detailLine('Agence', '${owner['agencyName'] ?? '-'}'),
                    _detailLine('Téléphone', '${owner['phone'] ?? '-'}'),
                    _detailLine(
                      'Vérifié',
                      owner['verified'] == true ? 'Oui' : 'Non',
                    ),
                    const Divider(height: 20),
                  ],
                  if (etudiant != null) ...[
                    const Text(
                      'Profil étudiant',
                      style: AppTextStyles.style(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    _detailLine('Nom', '${etudiant['nom'] ?? '-'}'),
                    _detailLine('Prénom', '${etudiant['prenom'] ?? '-'}'),
                    _detailLine('Téléphone', '${etudiant['phone'] ?? '-'}'),
                    _detailLine(
                      'Université',
                      '${etudiant['university'] ?? '-'}',
                    ),
                    const Divider(height: 20),
                  ],
                  _detailLine(
                    'Historique notifications',
                    '${notifications is List ? notifications.length : 0}',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fermer'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showAdminError(
        context,
        'Erreur details: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const AppSpacingInsets.only(bottom: 6),
      child: Text('$label: $value'),
    );
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<String?> _showReasonDialog({
    required String title,
    required String description,
    required String confirmLabel,
  }) async {
    String selectedReason = _defaultActionReasons.first;
    final customReasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 460,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description,
                    style: const AppTextStyles.style(
                      color: AppColors.hexFF64748B,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  StatefulBuilder(
                    builder: (context, setModalState) {
                      final showCustom = selectedReason == 'Autre';
                      return Column(
                        children: [
                          DropdownButtonFormField<String>(
                            initialValue: selectedReason,
                            decoration: const InputDecoration(
                              labelText: 'Motif',
                              border: OutlineInputBorder(),
                            ),
                            items: _defaultActionReasons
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
                          if (showCustom) ...[
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: customReasonCtrl,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Cause personnalisée',
                                hintText: 'Décris la cause de façon claire',
                                border: OutlineInputBorder(),
                              ),
                              validator: (value) {
                                final text = (value ?? '').trim();
                                if (text.length < 6) {
                                  return 'Écris au moins 6 caractères';
                                }
                                return null;
                              },
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                if (selectedReason == 'Autre' &&
                    !(formKey.currentState?.validate() ?? false)) {
                  return;
                }
                final reason = selectedReason == 'Autre'
                    ? customReasonCtrl.text.trim()
                    : selectedReason;
                Navigator.pop(ctx, reason);
              },
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );

    customReasonCtrl.dispose();
    return result;
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<void> _editUser(Map<String, dynamic> user) async {
    if (!_ensureCanManageUsers()) return;

    final formKey = GlobalKey<FormState>();
    final usernameCtrl = TextEditingController(
      text: user['username']?.toString() ?? '',
    );
    final emailCtrl = TextEditingController(
      text: user['email']?.toString() ?? '',
    );

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modifier utilisateur'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: usernameCtrl,
                decoration: const InputDecoration(labelText: 'Nom utilisateur'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Champ requis' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Champ requis' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );

    if (shouldSave != true || !mounted) return;
    try {
      await widget._updateUserUseCase(user['id'], {
        'username': usernameCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
      });
      if (!mounted) return;
      await _loadUsers();
      if (!mounted) return;
      showAdminSuccess(context, 'Utilisateur modifie avec succes');
    } catch (e) {
      if (!mounted) return;
      showAdminError(
        context,
        'Erreur modification: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // Execute l'action metier puis adapte l'UI selon succes/erreur.
  Future<void> _toggleBlocked(Map<String, dynamic> user) async {
    if (!_ensureCanManageUsers()) return;

    final role = (user['user_role'] ?? '').toString().toLowerCase();
    final isAdmin = role == 'admin' || role == 'super_admin';
    final isAdminInactive =
        (user['admin_status'] ?? '').toString().toLowerCase() == 'inactive';
    final isBlocked = user['blocked'] == true;
    final willDisable = isAdmin ? !isAdminInactive : !isBlocked;

    String? reason;
    if (willDisable) {
      reason = await _showReasonDialog(
        title: isAdmin ? 'Désactiver admin' : 'Bloquer utilisateur',
        description:
            'Sélectionne la cause. Cette cause sera envoyée par email SMTP au compte concerné.',
        confirmLabel: isAdmin ? 'Désactiver' : 'Bloquer',
      );
      if (reason == null || !mounted) return;
    }

    try {
      await widget._blockUserUseCase(user['id'], willDisable, reason: reason);
      if (!mounted) return;
      await _loadUsers();
      if (!mounted) return;
      showAdminSuccess(
        context,
        isAdmin
            ? (!isAdminInactive ? 'Admin desactive' : 'Admin active')
            : (!isBlocked ? 'Utilisateur bloque' : 'Utilisateur debloque'),
      );
    } catch (e) {
      if (!mounted) return;
      showAdminError(
        context,
        'Erreur statut: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // Supprime l'element cible apres verification, puis rafraichit les donnees.
  Future<void> _deleteUser(int userId) async {
    if (!_ensureCanManageUsers()) return;

    final reason = await _showReasonDialog(
      title: 'Supprimer utilisateur',
      description:
          'Cette action est définitive. Le motif sera envoyé par email SMTP à l’utilisateur.',
      confirmLabel: 'Supprimer',
    );

    if (reason == null || !mounted) return;
    try {
      await widget._deleteUserUseCase(userId, reason: reason);
      if (!mounted) return;
      await _loadUsers();
      if (!mounted) return;
      showAdminSuccess(context, 'Utilisateur supprime');
    } catch (e) {
      if (!mounted) return;
      showAdminError(
        context,
        'Erreur suppression: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'super_admin':
        return AppColors.hexFFDC2626;
      case 'admin':
        return AppColors.hexFF7C3AED;
      case 'owner':
        return AppColors.hexFF0EA5E9;
      default:
        return AppColors.hexFF2563EB;
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  String _roleLabel(String role) {
    switch (role) {
      case 'super_admin':
        return 'Super Admin';
      case 'admin':
        return 'Admin';
      case 'owner':
        return 'Propriétaire';
      default:
        return 'Étudiant';
    }
  }

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalUsers / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: AppColors.hexFFF4F6FB,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        surfaceTintColor: AppColors.white,
        title: const Text(
          'Gestion des utilisateurs',
          style: AppTextStyles.style(
            fontWeight: FontWeight.w700,
            color: AppColors.hexFF1E293B,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.hexFF1E293B),
        actions: [
          IconButton(
            onPressed: _loadUsers,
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
                  onChanged: (_) => _loadUsers(),
                  decoration: InputDecoration(
                    hintText: 'Rechercher utilisateurs...',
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
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedRole,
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
                            child: Text('Tous les rôles'),
                          ),
                          DropdownMenuItem(
                            value: 'student',
                            child: Text('Étudiants'),
                          ),
                          DropdownMenuItem(
                            value: 'owner',
                            child: Text('Propriétaires'),
                          ),
                          DropdownMenuItem(
                            value: 'admin',
                            child: Text('Admins'),
                          ),
                          DropdownMenuItem(
                            value: 'super_admin',
                            child: Text('Super Admins'),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _selectedRole = v ?? '');
                          _loadUsers();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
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
                            value: 'active',
                            child: Text('Actifs'),
                          ),
                          DropdownMenuItem(
                            value: 'inactive',
                            child: Text('Inactifs'),
                          ),
                          DropdownMenuItem(
                            value: 'blocked',
                            child: Text('Bloqués'),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _selectedStatus = v ?? '');
                          _loadUsers();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_errorMessage != null) buildAdminInlineError(_errorMessage!),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _users.isEmpty
                ? const Center(
                    child: Text(
                      'Aucun utilisateur',
                      style: AppTextStyles.style(color: AppColors.hexFF64748B),
                    ),
                  )
                : ListView.separated(
                    padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 18),
                    itemCount: _users.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) {
                      final user = _users[idx];
                      final username = (user['username'] ?? 'Utilisateur')
                          .toString();
                      final email = (user['email'] ?? '').toString();
                      final role = (user['user_role'] ?? 'student')
                          .toString()
                          .toLowerCase();
                      final isAdminRole =
                          role == 'admin' || role == 'super_admin';
                      final blocked = user['blocked'] == true;
                      final adminStatus = (user['admin_status'] ?? '')
                          .toString()
                          .toLowerCase();
                      final statusText = isAdminRole
                          ? (adminStatus == 'inactive' ? 'Inactif' : 'Actif')
                          : (blocked ? 'Bloqué' : 'Actif');
                      final statusBg = statusText == 'Bloqué'
                          ? AppColors.hexFFFEE2E2
                          : statusText == 'Inactif'
                          ? AppColors.hexFFFFEDD5
                          : AppColors.hexFFDCFCE7;
                      final statusFg = statusText == 'Bloqué'
                          ? AppColors.hexFFB91C1C
                          : statusText == 'Inactif'
                          ? AppColors.hexFF9A3412
                          : AppColors.hexFF15803D;
                      final adminZone = (user['admin_zone'] ?? '')
                          .toString()
                          .trim();
                      final lastActivity =
                          (user['last_admin_activity_at'] ?? '')
                              .toString()
                              .trim();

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
                            CircleAvatar(
                              radius: 26,
                              backgroundColor: AppColors.hexFFEAF0FF,
                              child: Text(
                                username.substring(0, 1).toUpperCase(),
                                style: const AppTextStyles.style(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                ),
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
                                          username,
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
                                          color: _roleColor(role),
                                          borderRadius: AppRadius.circular(999),
                                        ),
                                        child: Text(
                                          _roleLabel(role),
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
                                    email.isEmpty
                                        ? 'Email non renseigné'
                                        : email,
                                    style: const AppTextStyles.style(
                                      color: AppColors.hexFF64748B,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      Container(
                                        padding:
                                            const AppSpacingInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                        decoration: BoxDecoration(
                                          color: statusBg,
                                          borderRadius: AppRadius.circular(999),
                                        ),
                                        child: Text(
                                          statusText,
                                          style: AppTextStyles.style(
                                            color: statusFg,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (isAdminRole && adminZone.isNotEmpty)
                                        Container(
                                          padding:
                                              const AppSpacingInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                          decoration: BoxDecoration(
                                            color: AppColors.hexFFEFF6FF,
                                            borderRadius: AppRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text(
                                            'Zone ${adminZone[0].toUpperCase()}${adminZone.substring(1)}',
                                            style: const AppTextStyles.style(
                                              color: AppColors.hexFF1D4ED8,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      if (isAdminRole &&
                                          lastActivity.isNotEmpty)
                                        Container(
                                          padding:
                                              const AppSpacingInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                          decoration: BoxDecoration(
                                            color: AppColors.hexFFF1F5F9,
                                            borderRadius: AppRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text(
                                            'Dernière activité: $lastActivity',
                                            style: const AppTextStyles.style(
                                              color: AppColors.hexFF475569,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      OutlinedButton.icon(
                                        onPressed: () => _showUserDetails(user),
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Détails'),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () => _editUser(user),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Modifier'),
                                      ),
                                      FilledButton.tonalIcon(
                                        onPressed: () => _toggleBlocked(user),
                                        icon: Icon(
                                          isAdminRole
                                              ? (adminStatus == 'inactive'
                                                    ? Icons.toggle_on_rounded
                                                    : Icons.toggle_off_rounded)
                                              : (blocked
                                                    ? Icons.lock_open_rounded
                                                    : Icons
                                                          .lock_outline_rounded),
                                          size: 18,
                                        ),
                                        label: Text(
                                          isAdminRole
                                              ? (adminStatus == 'inactive'
                                                    ? 'Activer admin'
                                                    : 'Désactiver admin')
                                              : (blocked
                                                    ? 'Débloquer'
                                                    : 'Bloquer'),
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            _deleteUser(user['id']),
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
                          _loadUsers();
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
                          _loadUsers();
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
