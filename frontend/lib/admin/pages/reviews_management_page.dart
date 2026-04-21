import 'package:flutter/material.dart';
import 'package:smartstay/admin/data/api_admin_dashboard_repository.dart';

class ReviewsManagementPage extends StatefulWidget {
  const ReviewsManagementPage({super.key});

  @override
  State<ReviewsManagementPage> createState() => _ReviewsManagementPageState();
}

class _ReviewsManagementPageState extends State<ReviewsManagementPage> {
  final _repository = ApiAdminDashboardRepository();
  List<Map<String, dynamic>> _reviews = [];
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalReviews = 0;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final result = await _repository.getReviews(page: _currentPage);

      if (!mounted) return;
      setState(() {
        _reviews = List<Map<String, dynamic>>.from(result['data'] ?? []);
        _totalReviews = result['meta']?['pagination']?['total'] ?? 0;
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

  Future<void> _deleteReview(int reviewId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer'),
        content: const Text('Supprimer cet avis?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Non')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Oui')),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await _repository.deleteReview(reviewId);
      if (!mounted) return;
      await _loadReviews();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Avis supprimé')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur: ${e.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalReviews / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Gestion des avis'),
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
                child: Text(_errorMessage!, style: TextStyle(color: Colors.red.shade700)),
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _reviews.isEmpty
                    ? const Center(child: Text('Aucun avis'))
                    : ListView.builder(
                        itemCount: _reviews.length,
                        itemBuilder: (ctx, idx) {
                          final review = _reviews[idx];
                          final rawComment =
                              review['comment']?.toString() ??
                              review['message']?.toString() ??
                              review['content']?.toString() ??
                              '';
                          final preview = rawComment.length > 60
                              ? '${rawComment.substring(0, 60)}...'
                              : (rawComment.isEmpty ? 'Aucun commentaire' : rawComment);
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Text('${review['rating'] ?? 0}★'),
                              ),
                              title: Text(
                                'Avis: ${review['rating'] ?? 'N/A'}/5',
                              ),
                              subtitle: Text(
                                preview,
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _deleteReview(review['id']),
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
                          _loadReviews();
                        }
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('${_currentPage + 1}/$maxPage'),
                IconButton(
                  onPressed: _currentPage < maxPage - 1
                      ? () {
                          setState(() => _currentPage++);
                          _loadReviews();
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
