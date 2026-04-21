import 'package:flutter/material.dart';
import 'package:smartstay/admin/data/api_admin_dashboard_repository.dart';
import 'package:smartstay/core/constants/app_color.dart';

class UsersManagementPage extends StatefulWidget {
  const UsersManagementPage({super.key});

  @override
  State<UsersManagementPage> createState() => _UsersManagementPageState();
}

class _UsersManagementPageState extends State<UsersManagementPage> {
  final _repository = ApiAdminDashboardRepository();
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _users = [];
  String _selectedRole = '';
  String _selectedStatus = '';
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalUsers = 0;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  bool? get _blockedFilter {
    if (_selectedStatus == 'active') return false;
    if (_selectedStatus == 'blocked') return true;
    return null;
  }

  Future<void> _loadUsers() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final result = await _repository.getUsers(
        role: _selectedRole.isEmpty ? null : _selectedRole,
        blocked: _blockedFilter,
        search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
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

  Future<void> _showUserDetails(Map<String, dynamic> user) async {
    try {
      final result = await _repository.getUser(user['id']);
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
                  _detailLine('Statut', data['blocked'] == true ? 'Bloqué' : 'Actif'),
                  _detailLine('Confirmé', data['confirmed'] == true ? 'Oui' : 'Non'),
                  const Divider(height: 20),
                  if (owner != null) ...[
                    const Text('Profil propriétaire', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    _detailLine('Agence', '${owner['agencyName'] ?? '-'}'),
                    _detailLine('Téléphone', '${owner['phone'] ?? '-'}'),
                    _detailLine('Vérifié', owner['verified'] == true ? 'Oui' : 'Non'),
                    const Divider(height: 20),
                  ],
                  if (etudiant != null) ...[
                    const Text('Profil étudiant', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    _detailLine('Nom', '${etudiant['nom'] ?? '-'}'),
                    _detailLine('Prénom', '${etudiant['prenom'] ?? '-'}'),
                    _detailLine('Téléphone', '${etudiant['phone'] ?? '-'}'),
                    _detailLine('Université', '${etudiant['university'] ?? '-'}'),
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer')),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur détails: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text('$label: $value'),
    );
  }

  Future<void> _editUser(Map<String, dynamic> user) async {
    final formKey = GlobalKey<FormState>();
    final usernameCtrl = TextEditingController(text: user['username']?.toString() ?? '');
    final emailCtrl = TextEditingController(text: user['email']?.toString() ?? '');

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
                validator: (v) => (v ?? '').trim().isEmpty ? 'Champ requis' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Champ requis' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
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
      await _repository.updateUser(user['id'], {
        'username': usernameCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
      });
      if (!mounted) return;
      await _loadUsers();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Utilisateur modifié avec succès')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur modification: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Future<void> _toggleBlocked(Map<String, dynamic> user) async {
    final isBlocked = user['blocked'] == true;
    try {
      await _repository.blockUser(user['id'], !isBlocked);
      if (!mounted) return;
      await _loadUsers();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(!isBlocked ? 'Utilisateur bloqué' : 'Utilisateur débloqué')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur statut: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Future<void> _deleteUser(int userId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer utilisateur'),
        content: const Text('Confirmer la suppression de ce compte ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    try {
      await _repository.deleteUser(userId);
      if (!mounted) return;
      await _loadUsers();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Utilisateur supprimé')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur suppression: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'admin':
        return const Color(0xFF7C3AED);
      case 'owner':
        return const Color(0xFF0EA5E9);
      default:
        return const Color(0xFF2563EB);
    }
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'owner':
        return 'Propriétaire';
      default:
        return 'Étudiant';
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalUsers / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: const Text(
          'Gestion des utilisateurs',
          style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
        actions: [
          IconButton(onPressed: _loadUsers, icon: const Icon(Icons.refresh_rounded)),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE7ECF3))),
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
                    fillColor: const Color(0xFFF8FAFE),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedRole,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFF8FAFE),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: '', child: Text('Tous les rôles')),
                          DropdownMenuItem(value: 'student', child: Text('Étudiants')),
                          DropdownMenuItem(value: 'owner', child: Text('Propriétaires')),
                          DropdownMenuItem(value: 'admin', child: Text('Admins')),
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
                        value: _selectedStatus,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFF8FAFE),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: '', child: Text('Tous les statuts')),
                          DropdownMenuItem(value: 'active', child: Text('Actifs')),
                          DropdownMenuItem(value: 'blocked', child: Text('Bloqués')),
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
          if (_errorMessage != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDA4AF)),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Color(0xFFBE123C), fontWeight: FontWeight.w600),
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _users.isEmpty
                    ? const Center(
                        child: Text('Aucun utilisateur', style: TextStyle(color: Color(0xFF64748B))),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                        itemCount: _users.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (ctx, idx) {
                          final user = _users[idx];
                          final username = (user['username'] ?? 'Utilisateur').toString();
                          final email = (user['email'] ?? '').toString();
                          final role = (user['user_role'] ?? 'student').toString().toLowerCase();
                          final blocked = user['blocked'] == true;

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE7ECF3)),
                              boxShadow: const [
                                BoxShadow(color: Color(0x120F172A), blurRadius: 14, offset: Offset(0, 6)),
                              ],
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 26,
                                  backgroundColor: const Color(0xFFEAF0FF),
                                  child: Text(
                                    username.substring(0, 1).toUpperCase(),
                                    style: const TextStyle(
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
                                              style: const TextStyle(
                                                fontSize: 19,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1E293B),
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: _roleColor(role),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              _roleLabel(role),
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        email.isEmpty ? 'Email non renseigné' : email,
                                        style: const TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: blocked
                                                  ? const Color(0xFFFEE2E2)
                                                  : const Color(0xFFDCFCE7),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              blocked ? 'Bloqué' : 'Actif',
                                              style: TextStyle(
                                                color: blocked ? const Color(0xFFB91C1C) : const Color(0xFF15803D),
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () => _showUserDetails(user),
                                            icon: const Icon(Icons.visibility_outlined, size: 18),
                                            label: const Text('Détails'),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () => _editUser(user),
                                            icon: const Icon(Icons.edit_outlined, size: 18),
                                            label: const Text('Modifier'),
                                          ),
                                          FilledButton.tonalIcon(
                                            onPressed: () => _toggleBlocked(user),
                                            icon: Icon(
                                              blocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                                              size: 18,
                                            ),
                                            label: Text(blocked ? 'Débloquer' : 'Bloquer'),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () => _deleteUser(user['id']),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(0xFFB91C1C),
                                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                                            ),
                                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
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
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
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
                  style: const TextStyle(color: Color(0xFF334155), fontWeight: FontWeight.w700),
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

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }
}
