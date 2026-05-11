/*
 *  Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran admin: gere les interactions utilisateur et affiche les donnees metier.
import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/can_view_audit_logs_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_activity_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/constants/app_color.dart';

// Widget page: point d'entree de cet ecran admin.
class AuditLogsPage extends StatefulWidget {
  AuditLogsPage({
    super.key,
    this.initialSearch,
    GetAdminActivityUseCase? getAdminActivityUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
    CanViewAuditLogsUseCase? canViewAuditLogsUseCase,
  }) : _getAdminActivityUseCase =
           getAdminActivityUseCase ??
           InjectionContainer.I.admin.getAdminActivityUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase,
       _canViewAuditLogsUseCase =
           canViewAuditLogsUseCase ??
           InjectionContainer.I.admin.canViewAuditLogsUseCase;

  final GetAdminActivityUseCase _getAdminActivityUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;
  final CanViewAuditLogsUseCase _canViewAuditLogsUseCase;
  final String? initialSearch;

  @override
  State<AuditLogsPage> createState() => _AuditLogsPageState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _AuditLogsPageState extends State<AuditLogsPage> {
  // Controleur du champ "action" (ex: USER_DELETE, LOGEMENT_UPDATE...).
  final _actionCtrl = TextEditingController();
  // Controleur de la recherche globale (texte libre sur plusieurs colonnes).
  final _searchCtrl = TextEditingController();

  // Donnees recues du backend pour la page courante.
  List<Map<String, dynamic>> _logs = [];
  // Profil d'acces admin courant (sert au controle des permissions).
  AdminAccessProfile? _accessProfile;
  // Filtres selectionnes dans l'UI.
  String _selectedStatus = '';
  String _selectedTargetType = '';
  String _selectedZone = '';
  int? _selectedAdminUserId;
  // Filtres de periode (date debut / date fin).
  DateTime? _fromDate;
  DateTime? _toDate;
  // Etat de pagination.
  int _currentPage = 0;
  int _totalLogs = 0;
  // Etat d'affichage (loader / erreur).
  bool _isLoading = false;
  String? _errorMessage;

  // Precharge la recherche initiale (si fournie) puis lance le controle d'acces + premier chargement.
  @override
  void initState() {
    super.initState();
    if ((widget.initialSearch ?? '').trim().isNotEmpty) {
      _searchCtrl.text = widget.initialSearch!.trim();
    }
    _initialize();
  }

  // Convertit proprement une valeur dynamique en map exploitable pour l'UI.
  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.map((k, v) => MapEntry('$k', v));
    return const <String, dynamic>{};
  }

  // Verifie le profil admin: seuls les super-admins peuvent voir les logs d'audit.
  Future<void> _initialize() async {
    try {
      // 1) On recupere le profil admin courant.
      final profile = await widget._getAdminAccessProfileUseCase();
      if (!mounted) return;
      // 2) Si le role ne permet pas l'audit, on bloque ici avec un message clair.
      if (!widget._canViewAuditLogsUseCase(profile)) {
        setState(() {
          _accessProfile = profile;
          _errorMessage = 'Acces reserve au super administrateur';
          _isLoading = false;
        });
        return;
      }
      // 3) Si acces autorise: on sauvegarde le profil puis on charge les logs.
      setState(() => _accessProfile = profile);
      await _loadLogs();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Construit les filtres actifs puis recupere la page de logs depuis le backend.
  Future<void> _loadLogs() async {
    // Double securite: meme si l'UI est ouverte, on reverifie toujours l'acces.
    if (_accessProfile != null &&
        !widget._canViewAuditLogsUseCase(_accessProfile!)) {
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
      // On envoie uniquement les filtres remplis; sinon null pour "pas de filtre".
      final result = await widget._getAdminActivityUseCase(
        page: _currentPage,
        status: _selectedStatus.isEmpty ? null : _selectedStatus,
        action: _actionCtrl.text.trim().isEmpty
            ? null
            : _actionCtrl.text.trim(),
        targetType: _selectedTargetType.isEmpty ? null : _selectedTargetType,
        adminUserId: _selectedAdminUserId,
        adminZone: _selectedZone.isEmpty ? null : _selectedZone,
        dateFrom: _fromDate?.toIso8601String(),
        dateTo: _toDate
            ?.add(const Duration(hours: 23, minutes: 59, seconds: 59))
            .toIso8601String(),
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
      );

      if (!mounted) return;
      setState(() {
        // "data" = liste des elements, "meta.pagination.total" = total backend.
        _logs = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _totalLogs = result['meta']?['pagination']?['total'] ?? 0;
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

  // Nettoie les controllers texte pour eviter les fuites memoire.
  @override
  void dispose() {
    _actionCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // Choisit la date de debut et recharge immediatement la liste.
  Future<void> _pickFromDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDate: _fromDate ?? DateTime.now(),
    );
    if (picked == null) return;
    setState(() => _fromDate = picked);
    _loadLogs();
  }

  // Choisit la date de fin et recharge immediatement la liste.
  Future<void> _pickToDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDate: _toDate ?? DateTime.now(),
    );
    if (picked == null) return;
    setState(() => _toDate = picked);
    _loadLogs();
  }

  // Reinitialise tous les filtres (texte, dates, status, zone, admin) puis relance la recherche.
  void _resetFilters() {
    setState(() {
      // Quand on reset, on repart depuis la premiere page.
      _currentPage = 0;
      _selectedStatus = '';
      _selectedTargetType = '';
      _selectedZone = '';
      _selectedAdminUserId = null;
      _fromDate = null;
      _toDate = null;
      _actionCtrl.clear();
      _searchCtrl.clear();
    });
    _loadLogs();
  }

  // Formate une date pour les boutons de filtre (YYYY-MM-DD).
  String _fmtDate(DateTime? date) {
    if (date == null) return 'Choisir date';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  // Extrait un motif lisible depuis details.reason ou details.deleteReason.
  String _extractReason(Map<String, dynamic> item) {
    // Les anciennes et nouvelles actions n'utilisent pas toujours la meme cle.
    // On tente d'abord "reason", puis "deleteReason".
    final details = _asMap(item['details']);
    final reason = details['reason']?.toString().trim() ?? '';
    if (reason.isNotEmpty) return reason;
    final deleteReason = details['deleteReason']?.toString().trim() ?? '';
    if (deleteReason.isNotEmpty) return deleteReason;
    return '-';
  }

  // Ouvre une fenetre detaillee avec le contexte complet de l'action admin selectionnee.
  void _showLogDetails(Map<String, dynamic> item) {
    // On ouvre un recap complet du log pour faciliter un audit manuel.
    final admin = _asMap(item['adminUser']);
    final details = _asMap(item['details']);
    final adminRole = (admin['admin_role'] ?? admin['user_role'] ?? '-')
        .toString();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Detail du log'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Action: ${item['action'] ?? '-'}'),
                const SizedBox(height: 8),
                Text('Status: ${item['status'] ?? '-'}'),
                const SizedBox(height: 8),
                Text(
                  'Target: ${item['targetType'] ?? '-'} #${item['targetId'] ?? '-'}',
                ),
                const SizedBox(height: 8),
                Text('Admin: ${admin['email'] ?? admin['username'] ?? '-'}'),
                const SizedBox(height: 8),
                Text('Role: $adminRole'),
                const SizedBox(height: 8),
                Text('Zone: ${admin['admin_zone'] ?? '-'}'),
                const SizedBox(height: 8),
                Text('Date: ${item['createdAt'] ?? '-'}'),
                const SizedBox(height: 8),
                Text('Reason: ${_extractReason(item)}'),
                const SizedBox(height: 12),
                const Text(
                  'Details',
                  style: AppTextStyles.style(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(details.isEmpty ? '{}' : details.toString()),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  // Rend la page: barre de filtres, liste des logs, et pagination.
  Widget build(BuildContext context) {
    // Taille backend actuelle: 25 elements par page.
    final pageSize = 25;
    // Nombre max de pages (au moins 1 pour garder un affichage stable "1/1").
    final maxPage = ((_totalLogs / pageSize).ceil()).clamp(1, 999999);
    // Ces options sont derivees des logs affiches et servent aux dropdowns.
    final adminOptions = <Map<String, dynamic>>[];
    final zoneOptions = <String>{};
    for (final item in _logs) {
      final admin = _asMap(item['adminUser']);
      if ((admin['id'] as num?) != null) {
        adminOptions.add(admin);
      }
      final zone = admin['admin_zone']?.toString();
      if (zone != null && zone.trim().isNotEmpty) {
        zoneOptions.add(zone.trim().toLowerCase());
      }
    }
    final availableAdminIds = adminOptions
        .map((admin) => (admin['id'] as num).toInt())
        .toSet();
    final effectiveSelectedAdminUserId =
        (_selectedAdminUserId != null &&
            availableAdminIds.contains(_selectedAdminUserId))
        ? _selectedAdminUserId
        : null;
    final effectiveSelectedZone =
        _selectedZone.isNotEmpty && zoneOptions.contains(_selectedZone)
        ? _selectedZone
        : '';

    return Scaffold(
      backgroundColor: AppColors.hexFFF5F7FB,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: const Text('Activite administrateur'),
        actions: [
          IconButton(
            onPressed: _loadLogs,
            icon: const Icon(Icons.refresh_rounded),
          ),
          TextButton(
            onPressed: _resetFilters,
            child: const Text('Reinitialiser'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Zone filtres: l'utilisateur ajuste la recherche avant la liste.
          Padding(
            padding: const AppSpacingInsets.all(16),
            child: Column(
              children: [
                // Recherche globale: declenchee sur "Entrer".
                TextField(
                  controller: _searchCtrl,
                  onSubmitted: (_) => _loadLogs(),
                  decoration: InputDecoration(
                    hintText: 'Recherche globale (action, cible, statut...)',
                    prefixIcon: const Icon(Icons.manage_search_rounded),
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Filtre action: recharge instantanee a chaque changement.
                TextField(
                  controller: _actionCtrl,
                  onChanged: (_) => _loadLogs(),
                  decoration: InputDecoration(
                    hintText: 'Action (ex: USER_DELETE)',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Ligne 1 des filtres: statut d'execution + type de cible.
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedStatus,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.circular(8),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: '',
                            child: Text('Tous statuts'),
                          ),
                          DropdownMenuItem(
                            value: 'success',
                            child: Text('Success'),
                          ),
                          DropdownMenuItem(
                            value: 'failed',
                            child: Text('Failed'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedStatus = value ?? '');
                          _loadLogs();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedTargetType,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.circular(8),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: '',
                            child: Text('Tous types'),
                          ),
                          DropdownMenuItem(value: 'user', child: Text('User')),
                          DropdownMenuItem(
                            value: 'owner',
                            child: Text('Owner'),
                          ),
                          DropdownMenuItem(
                            value: 'logement',
                            child: Text('Logement'),
                          ),
                          DropdownMenuItem(
                            value: 'publication',
                            child: Text('Publication'),
                          ),
                          DropdownMenuItem(
                            value: 'colocation_publication',
                            child: Text('Colocation publication'),
                          ),
                          DropdownMenuItem(
                            value: 'report',
                            child: Text('Report'),
                          ),
                          DropdownMenuItem(
                            value: 'review',
                            child: Text('Review'),
                          ),
                          DropdownMenuItem(
                            value: 'message',
                            child: Text('Message'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedTargetType = value ?? '');
                          _loadLogs();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Ligne 2 des filtres: admin executeur + zone admin.
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: effectiveSelectedAdminUserId,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.circular(8),
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Tous admins'),
                          ),
                          ...adminOptions.map((admin) {
                            final id = (admin['id'] as num).toInt();
                            final label =
                                admin['email']?.toString().isNotEmpty == true
                                ? admin['email'].toString()
                                : (admin['username']?.toString() ??
                                      'admin#$id');
                            return DropdownMenuItem<int?>(
                              value: id,
                              child: Text(label),
                            );
                          }),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedAdminUserId = value);
                          _loadLogs();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: effectiveSelectedZone,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.circular(8),
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String>(
                            value: '',
                            child: Text('Toutes zones'),
                          ),
                          ...zoneOptions.map(
                            (zone) => DropdownMenuItem<String>(
                              value: zone,
                              child: Text(zone),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedZone = value ?? '');
                          _loadLogs();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Ligne 3 des filtres: bornes de date.
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickFromDate,
                        icon: const Icon(Icons.event_rounded),
                        label: Text('Du: ${_fmtDate(_fromDate)}'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickToDate,
                        icon: const Icon(Icons.event_available_rounded),
                        label: Text('Au: ${_fmtDate(_toDate)}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // En cas d'erreur backend/reseau, on affiche une alerte inline.
          if (_errorMessage != null) buildAdminInlineError(_errorMessage!),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _logs.isEmpty
                ? const Center(child: Text('Aucun log admin'))
                : ListView.builder(
                    itemCount: _logs.length,
                    itemBuilder: (ctx, idx) {
                      // Chaque carte resume un log; le clic ouvre le detail complet.
                      final item = _logs[idx];
                      final status = (item['status'] ?? 'success').toString();
                      final statusColor = status == 'failed'
                          ? AppColors.red
                          : AppColors.green;
                      final admin = _asMap(item['adminUser']);
                      final adminLabel =
                          admin['email']?.toString().isNotEmpty == true
                          ? admin['email'].toString()
                          : (admin['username']?.toString() ?? 'admin');
                      final adminRole =
                          (admin['admin_role'] ?? admin['user_role'] ?? '-')
                              .toString();
                      final reason = _extractReason(item);

                      return Card(
                        margin: const AppSpacingInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: ListTile(
                          onTap: () => _showLogDetails(item),
                          leading: Icon(
                            status == 'failed'
                                ? Icons.error_outline
                                : Icons.verified_rounded,
                            color: statusColor,
                          ),
                          title: Text(
                            '${item['action'] ?? 'UNKNOWN'} • ${item['targetType'] ?? '-'}',
                          ),
                          subtitle: Text(
                            'admin: $adminLabel • role: $adminRole • zone: ${admin['admin_zone'] ?? '-'} • cible: ${item['targetId'] ?? '-'}\nreason: $reason • ${item['createdAt'] ?? ''}',
                          ),
                          isThreeLine: true,
                          trailing: Chip(
                            label: Text(status),
                            backgroundColor: statusColor,
                            labelStyle: const AppTextStyles.style(
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          // Pagination simple: page precedente / suivante.
          Padding(
            padding: const AppSpacingInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _currentPage > 0
                      ? () {
                          setState(() => _currentPage--);
                          _loadLogs();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('${_currentPage + 1}/$maxPage'),
                IconButton(
                  onPressed: _currentPage < maxPage - 1
                      ? () {
                          setState(() => _currentPage++);
                          _loadLogs();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
