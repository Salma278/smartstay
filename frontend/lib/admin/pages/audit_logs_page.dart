import 'package:flutter/material.dart';
import 'package:smartstay/admin/data/api_admin_dashboard_repository.dart';

class AuditLogsPage extends StatefulWidget {
  const AuditLogsPage({super.key});

  @override
  State<AuditLogsPage> createState() => _AuditLogsPageState();
}

class _AuditLogsPageState extends State<AuditLogsPage> {
  final _repository = ApiAdminDashboardRepository();
  final _actionCtrl = TextEditingController();

  List<Map<String, dynamic>> _logs = [];
  String _selectedStatus = '';
  int _currentPage = 0;
  int _totalLogs = 0;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final result = await _repository.getAuditLogs(
        page: _currentPage,
        status: _selectedStatus.isEmpty ? null : _selectedStatus,
        action: _actionCtrl.text.trim().isEmpty ? null : _actionCtrl.text.trim(),
      );

      if (!mounted) return;
      setState(() {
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

  @override
  void dispose() {
    _actionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalLogs / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Audit Logs Admin'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _actionCtrl,
                  onChanged: (_) => _loadLogs(),
                  decoration: InputDecoration(
                    hintText: 'Filtrer par action (ex: USER_DELETE)',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButton<String>(
                  value: _selectedStatus.isEmpty ? null : _selectedStatus,
                  hint: const Text('Tous les statuts'),
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Tous')),
                    DropdownMenuItem(value: 'success', child: Text('Success')),
                    DropdownMenuItem(value: 'failed', child: Text('Failed')),
                  ],
                  onChanged: (value) {
                    setState(() => _selectedStatus = value ?? '');
                    _loadLogs();
                  },
                ),
              ],
            ),
          ),
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade300),
                ),
                child: Text(_errorMessage!, style: TextStyle(color: Colors.red.shade700)),
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _logs.isEmpty
                    ? const Center(child: Text('Aucun log admin'))
                    : ListView.builder(
                        itemCount: _logs.length,
                        itemBuilder: (ctx, idx) {
                          final item = _logs[idx];
                          final status = (item['status'] ?? 'success').toString();
                          final statusColor = status == 'failed' ? Colors.red : Colors.green;
                          final admin = item['adminUser'] as Map<String, dynamic>? ?? const {};
                          final adminLabel = admin['email']?.toString().isNotEmpty == true
                              ? admin['email'].toString()
                              : (admin['username']?.toString() ?? 'admin');

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: ListTile(
                              leading: Icon(
                                status == 'failed' ? Icons.error_outline : Icons.verified_rounded,
                                color: statusColor,
                              ),
                              title: Text('${item['action'] ?? 'UNKNOWN'} • ${item['targetType'] ?? '-'}'),
                              subtitle: Text(
                                'admin: $adminLabel • cible: ${item['targetId'] ?? '-'}\n${item['createdAt'] ?? ''}',
                              ),
                              isThreeLine: true,
                              trailing: Chip(
                                label: Text(status),
                                backgroundColor: statusColor,
                                labelStyle: const TextStyle(color: Colors.white),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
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
