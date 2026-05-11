/*
 * Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Ecran admin: gere les interactions utilisateur et affiche les donnees metier.
import 'package:flutter/material.dart';
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/usecases/can_manage_admin_usecase.dart';
import 'package:smartstay/admin/domain/usecases/delete_review_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_admin_access_profile_usecase.dart';
import 'package:smartstay/admin/domain/usecases/get_reviews_usecase.dart';
import 'package:smartstay/admin/presentation/utils/admin_feedback.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/constants/app_color.dart';

// Widget page: point d'entree de cet ecran admin.
class ReviewsManagementPage extends StatefulWidget {
  ReviewsManagementPage({
    super.key,
    GetReviewsUseCase? getReviewsUseCase,
    DeleteReviewUseCase? deleteReviewUseCase,
    GetAdminAccessProfileUseCase? getAdminAccessProfileUseCase,
    CanManageAdminUseCase? canManageAdminUseCase,
  }) : _getReviewsUseCase =
           getReviewsUseCase ?? InjectionContainer.I.admin.getReviewsUseCase,
       _deleteReviewUseCase =
           deleteReviewUseCase ??
           InjectionContainer.I.admin.deleteReviewUseCase,
       _getAdminAccessProfileUseCase =
           getAdminAccessProfileUseCase ??
           InjectionContainer.I.admin.getAdminAccessProfileUseCase,
       _canManageAdminUseCase =
           canManageAdminUseCase ??
           InjectionContainer.I.admin.canManageAdminUseCase;

  final GetReviewsUseCase _getReviewsUseCase;
  final DeleteReviewUseCase _deleteReviewUseCase;
  final GetAdminAccessProfileUseCase _getAdminAccessProfileUseCase;
  final CanManageAdminUseCase _canManageAdminUseCase;

  @override
  State<ReviewsManagementPage> createState() => _ReviewsManagementPageState();
}

// Etat interne de la page: stocke filtres, donnees chargees et etats UI.
class _ReviewsManagementPageState extends State<ReviewsManagementPage> {
  List<Map<String, dynamic>> _reviews = [];
  AdminAccessProfile? _accessProfile;
  int _currentPage = 0;
  bool _isLoading = false;
  String? _errorMessage;
  int _totalReviews = 0;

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
      if (!widget._canManageAdminUseCase(profile)) {
        setState(() {
          _accessProfile = profile;
          _errorMessage = 'Acces reserve au super administrateur';
          _isLoading = false;
        });
        return;
      }
      setState(() => _accessProfile = profile);
      await _loadReviews();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Execute cette etape metier puis retourne le resultat attendu.
  bool _ensureCanManageReviews() {
    final profile = _accessProfile;
    final allowed = profile != null && widget._canManageAdminUseCase(profile);
    if (allowed) return true;
    showAdminError(context, 'Acces reserve au super administrateur');
    return false;
  }

  // Recupere les donnees depuis le backend puis met a jour l'etat de l'interface.
  Future<void> _loadReviews() async {
    final profile = _accessProfile;
    if (profile != null && !widget._canManageAdminUseCase(profile)) {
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
      final result = await widget._getReviewsUseCase(page: _currentPage);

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

  // Supprime l'element cible apres verification, puis rafraichit les donnees.
  Future<void> _deleteReview(int reviewId) async {
    if (!_ensureCanManageReviews()) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer'),
        content: const Text('Supprimer cet avis?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Non'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Oui'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await widget._deleteReviewUseCase(reviewId);
      if (!mounted) return;
      await _loadReviews();
      if (!mounted) return;
      showAdminSuccess(context, 'Avis supprime');
    } catch (e) {
      if (!mounted) return;
      showAdminError(
        context,
        'Erreur suppression: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  @override
  // Affiche l'etat courant de la page: chargement, erreur, vide ou contenu.
  Widget build(BuildContext context) {
    final pageSize = 25;
    final maxPage = ((_totalReviews / pageSize).ceil()).clamp(1, 999999);

    return Scaffold(
      backgroundColor: AppColors.hexFFF5F7FB,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: const Text('Gestion des avis'),
      ),
      body: Column(
        children: [
          if (_errorMessage != null) buildAdminInlineError(_errorMessage!),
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
                          : (rawComment.isEmpty
                                ? 'Aucun commentaire'
                                : rawComment);
                      return Card(
                        margin: const AppSpacingInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text('${review['rating'] ?? 0}★'),
                          ),
                          title: Text('Avis: ${review['rating'] ?? 'N/A'}/5'),
                          subtitle: Text(preview),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete,
                              color: AppColors.red,
                            ),
                            onPressed: () => _deleteReview(review['id']),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const AppSpacingInsets.all(16),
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
