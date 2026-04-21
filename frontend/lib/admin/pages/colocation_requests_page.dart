import 'package:flutter/material.dart';
import 'package:smartstay/admin/data/api_admin_dashboard_repository.dart';

class ColocationRequestsPage extends StatefulWidget {
  const ColocationRequestsPage({super.key});

  @override
  State<ColocationRequestsPage> createState() => _ColocationRequestsPageState();
}

class _ColocationRequestsPageState extends State<ColocationRequestsPage> {
  final _repository = ApiAdminDashboardRepository();
  List<Map<String, dynamic>> _requests = [];
  String _selectedStatus = '';
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalRequests = 0;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final result = await _repository.getColocationRequests(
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
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer demande'),
        content: const Text('Confirmer la suppression de cette demande de colocation ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      await _repository.deleteColocationRequest(requestId);
      if (!mounted) return;
      await _loadRequests();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demande supprimée')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur suppression: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'accepted':
        return const Color(0xFF16A34A);
      case 'rejected':
      case 'cancelled':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFFF59E0B);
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
      backgroundColor: const Color(0xFFF4F6FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: const Text(
          'Gestion des colocations',
          style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
        actions: [
          IconButton(onPressed: _loadRequests, icon: const Icon(Icons.refresh_rounded)),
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
                : _requests.isEmpty
                    ? const Center(child: Text('Aucune demande', style: TextStyle(color: Color(0xFF64748B))))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                        itemCount: _requests.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (ctx, idx) {
                          final request = _requests[idx];
                          final status = (request['status'] ?? 'pending').toString();
                          final requester = (request['requester']?['user']?['username'] ?? 'N/A').toString();
                          final receiver = (request['receiver']?['user']?['username'] ?? 'N/A').toString();
                          final logement = (request['logement']?['title'] ?? 'Logement').toString();
                          final budgetMin = request['budgetMin']?.toString();
                          final budgetMax = request['budgetMax']?.toString();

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
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEAF0FF),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.group_rounded, color: Color(0xFF2563EB)),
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
                                              color: _statusColor(status),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              _statusLabel(status),
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Logement: $logement',
                                        style: const TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                                      ),
                                      if ((budgetMin ?? '').isNotEmpty || (budgetMax ?? '').isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          'Budget: ${budgetMin ?? '-'} à ${budgetMax ?? '-'} TND',
                                          style: const TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                                        ),
                                      ],
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        onPressed: () => _deleteRequest(request['id']),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFFB91C1C),
                                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                                        ),
                                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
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
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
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
                  style: const TextStyle(color: Color(0xFF334155), fontWeight: FontWeight.w700),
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
