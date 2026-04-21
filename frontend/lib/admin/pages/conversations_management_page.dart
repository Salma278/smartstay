import 'package:flutter/material.dart';
import 'package:smartstay/admin/data/api_admin_dashboard_repository.dart';

class ConversationsManagementPage extends StatefulWidget {
  const ConversationsManagementPage({super.key});

  @override
  State<ConversationsManagementPage> createState() =>
      _ConversationsManagementPageState();
}

class _ConversationsManagementPageState
    extends State<ConversationsManagementPage> {
  final _repository = ApiAdminDashboardRepository();
  List<Map<String, dynamic>> _conversations = [];
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalConversations = 0;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final result = await _repository.getConversations(page: _currentPage);

      if (!mounted) return;
      setState(() {
        _conversations =
            List<Map<String, dynamic>>.from(result['data'] ?? []);
        _totalConversations =
            result['meta']?['pagination']?['total'] ?? 0;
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

  void _showConversationDetails(Map<String, dynamic> conv) {
    final studentName = conv['student']?['user']?['username'] ?? 'Étudiant';
    final ownerName = conv['owner']?['user']?['username'] ?? 'Propriétaire';
    final logementTitle = conv['logement']?['title'] ?? 'Logement';
    final createdAt = conv['createdAt']?.toString() ?? '-';
    final updatedAt = conv['updatedAt']?.toString() ?? '-';

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Détails conversation'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ID: ${conv['id']}'),
            const SizedBox(height: 8),
            Text('Étudiant: $studentName'),
            const SizedBox(height: 8),
            Text('Propriétaire: $ownerName'),
            const SizedBox(height: 8),
            Text('Logement: $logementTitle'),
            const SizedBox(height: 8),
            Text('Créée: $createdAt'),
            const SizedBox(height: 8),
            Text('Mise à jour: $updatedAt'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalConversations / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Gestion des conversations'),
      ),
      body: Column(
        children: [
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade300),
                ),
                child: Text(_errorMessage!,
                    style: TextStyle(color: Colors.red.shade700)),
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _conversations.isEmpty
                    ? const Center(child: Text('Aucune conversation'))
                    : ListView.builder(
                        itemCount: _conversations.length,
                        itemBuilder: (ctx, idx) {
                          final conv = _conversations[idx];
                          final studentName =
                              conv['student']?['user']?['username'] ??
                                  'Étudiant';
                          final ownerName =
                              conv['owner']?['user']?['username'] ??
                                  'Propriétaire';
                          final logement = conv['logement']?['title'] ??
                              'Logement';

                          return Card(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: ListTile(
                              leading: const Icon(Icons.chat),
                              title: Text('$studentName ↔ $ownerName'),
                              subtitle: Text('Logement: $logement'),
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'details') {
                                    _showConversationDetails(conv);
                                  }
                                },
                                itemBuilder: (ctx) => const [
                                  PopupMenuItem<String>(
                                    value: 'details',
                                    child: Text('Voir détails'),
                                  ),
                                ],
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
                          _loadConversations();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('${_currentPage + 1}/$maxPage'),
                IconButton(
                  onPressed: _currentPage < maxPage - 1
                      ? () {
                          setState(() => _currentPage++);
                          _loadConversations();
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
