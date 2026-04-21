import 'package:flutter/material.dart';
import 'package:smartstay/admin/data/api_admin_dashboard_repository.dart';
import 'package:smartstay/core/constants/app_color.dart';

class LogementsManagementPage extends StatefulWidget {
  const LogementsManagementPage({super.key});

  @override
  State<LogementsManagementPage> createState() => _LogementsManagementPageState();
}

class _LogementsManagementPageState extends State<LogementsManagementPage> {
  final _repository = ApiAdminDashboardRepository();
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _logements = [];
  String _selectedStatus = '';
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalLogements = 0;

  @override
  void initState() {
    super.initState();
    _loadLogements();
  }

  Future<void> _loadLogements() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final result = await _repository.getLogements(
        moderationStatus: _selectedStatus.isEmpty ? null : _selectedStatus,
        search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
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
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: const Text('Êtes-vous sûr de vouloir supprimer ce logement ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await _repository.deleteLogement(logementId);
      if (!mounted) return;
      await _loadLogements();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logement supprimé avec succès')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur suppression: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Future<void> _approveLogement(int logementId) async {
    try {
      await _repository.approveLogement(logementId);
      if (!mounted) return;
      await _loadLogements();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logement approuvé')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur approbation: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Future<void> _rejectLogement(int logementId) async {
    try {
      await _repository.rejectLogement(logementId);
      if (!mounted) return;
      await _loadLogements();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logement rejeté')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur rejet: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Future<void> _editLogement(Map<String, dynamic> logement) async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController(text: (logement['title'] ?? '').toString());
    final cityCtrl = TextEditingController(text: (logement['city'] ?? '').toString());
    final priceCtrl = TextEditingController(text: (logement['price'] ?? '').toString());
    final descriptionCtrl = TextEditingController(text: (logement['description'] ?? '').toString());
    String details = (logement['details'] ?? 'appartement').toString().toLowerCase();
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
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Titre requis' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'Ville'),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Ville requise' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: priceCtrl,
                    decoration: const InputDecoration(labelText: 'Prix'),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return 'Prix requis';
                      if (double.tryParse(value) == null) return 'Prix invalide';
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: details,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(value: 'studio', child: Text('Studio')),
                      DropdownMenuItem(value: 'appartement', child: Text('Appartement')),
                      DropdownMenuItem(value: 'colocation', child: Text('Colocation')),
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

    try {
      await _repository.updateLogement(
        logement['id'],
        {
          'title': titleCtrl.text.trim(),
          'city': cityCtrl.text.trim(),
          'price': double.parse(priceCtrl.text.trim()),
          'details': details,
          'description': descriptionCtrl.text.trim(),
        },
      );
      if (!mounted) return;
      await _loadLogements();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logement modifié avec succès')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur modification: ${e.toString().replaceFirst('Exception: ', '')}')),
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
        return const Color(0xFF2E7D32);
      case 'rejected':
        return const Color(0xFFD32F2F);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalLogements / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: const Text(
          'Gestion des logements',
          style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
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
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Color(0xFFE7ECF3)),
              ),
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
                DropdownButtonFormField<String>(
                  value: _selectedStatus.isEmpty ? '' : _selectedStatus,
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
                    DropdownMenuItem(value: 'pending', child: Text('En attente')),
                    DropdownMenuItem(value: 'approved', child: Text('Approuvés')),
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
                : _logements.isEmpty
                    ? const Center(
                        child: Text(
                          'Aucun logement trouvé',
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 16),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                        itemCount: _logements.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (ctx, idx) {
                          final logement = _logements[idx];
                          final status = (logement['moderationStatus'] ?? 'pending').toString();
                          final statusColor = _statusColor(status);
                          final title = (logement['title'] ?? 'Logement').toString();
                          final city = (logement['city'] ?? 'Ville inconnue').toString();
                          final price = logement['price']?.toString() ?? '-';
                          final type = (logement['details'] ?? 'logement').toString();

                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE7ECF3)),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x120F172A),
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
                                    color: const Color(0xFFEAF0FF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.home_rounded, color: AppColors.primary),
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
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1E293B),
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: statusColor,
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              _statusLabel(status),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '$city • $type • $price TND',
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () => _editLogement(logement),
                                            icon: const Icon(Icons.edit_outlined, size: 18),
                                            label: const Text('Modifier'),
                                          ),
                                          if (status == 'pending')
                                            FilledButton.icon(
                                              onPressed: () => _approveLogement(logement['id']),
                                              icon: const Icon(Icons.check_rounded, size: 18),
                                              label: const Text('Approuver'),
                                            ),
                                          if (status == 'pending')
                                            FilledButton.tonalIcon(
                                              onPressed: () => _rejectLogement(logement['id']),
                                              icon: const Icon(Icons.close_rounded, size: 18),
                                              label: const Text('Rejeter'),
                                            ),
                                          OutlinedButton.icon(
                                            onPressed: () => _deleteLogement(logement['id']),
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
                          _loadLogements();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text(
                  'Page ${_currentPage + 1}/$maxPage',
                  style: const TextStyle(
                    color: Color(0xFF334155),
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
