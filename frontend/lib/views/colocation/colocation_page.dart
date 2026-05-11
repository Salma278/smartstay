import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smartstay/core/auth/auth_provider.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/views/colocation/colocation_matching_provider.dart';
import 'package:smartstay/views/colocation/publish_colocation_page.dart';
import 'package:smartstay/views/colocation/roommate_chat_page.dart';

class ColocationPage extends StatefulWidget {
  const ColocationPage({super.key});

  @override
  State<ColocationPage> createState() => _ColocationPageState();
}

class _ColocationPageState extends State<ColocationPage> {
  final _fetchPostsUseCase =
      InjectionContainer.I.colocation.fetchColocationPostsUseCase;
  final _fetchMyPostsUseCase =
      InjectionContainer.I.colocation.fetchMyColocationPostsUseCase;
  final _deletePostUseCase =
      InjectionContainer.I.colocation.deleteColocationPostUseCase;
  final _contactUseCase =
      InjectionContainer.I.colocation.contactColocationPostUseCase;
  late final ColocationMatchingProvider _matchingProvider;

  bool _loading = true;
  String? _error;
  bool _studentOnlyAccess = false;
  List<ColocationPost> _posts = const [];
  List<ColocationPost> _myPosts = const [];

  @override
  void initState() {
    super.initState();
    _matchingProvider = ColocationMatchingProvider();
    _load();
  }

  @override
  void dispose() {
    _matchingProvider.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final authProvider = context.read<AuthProvider>();
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/colocation',
    );
    if (!allowed) return;
    if (!mounted) return;
    final session = authProvider.currentUser;
    if (session?.isStudent != true) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = null;
        _posts = const [];
        _myPosts = const [];
        _studentOnlyAccess = true;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _studentOnlyAccess = false;
    });
    try {
      final posts = await _fetchPostsUseCase();
      final myPosts = await _fetchMyPostsUseCase();
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _myPosts = myPosts;
      });
    } catch (error) {
      if (AuthFlow.isSessionExpiredError(error)) {
        if (!mounted) return;
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }

    // Charger les suggestions en arrière-plan de manière asynchrone sans bloquer la liste principale !
    try {
      await _matchingProvider.fetchMatches();
    } catch (e) {
      debugPrint('Erreur lors du chargement des suggestions: $e');
    }
  }

  Future<void> _openPublish() async {
    final published = await Navigator.of(
      context,
    ).pushNamed('/colocation/publish');
    if (published == true && mounted) {
      await _load();
    }
  }

  Future<void> _openEdit(ColocationPost post) async {
    final updated = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublishColocationPage(existingPost: post),
      ),
    );
    if (updated == true && mounted) {
      await _load();
    }
  }

  Future<void> _requestDelete(ColocationPost post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette annonce ?'),
        content: const Text(
          'La demande sera envoyée à l’admin. L’annonce reste visible jusqu’à validation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Demander suppression'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _deletePostUseCase(post.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Demande de suppression envoyée pour validation admin'),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _openDetails(ColocationPost post) async {
    await Navigator.of(context).pushNamed('/colocation/${post.id}');
    if (mounted) {
      await _load();
    }
  }

  Future<void> _openMatchedProfile(Map<String, dynamic> match) async {
    final postId = int.tryParse(match['postId']?.toString() ?? '');
    if (postId == null || postId <= 0) return;
    await Navigator.of(context).pushNamed('/colocation/$postId');
    if (mounted) {
      await _load();
    }
  }

  Future<void> _contactMatchedUser(Map<String, dynamic> match) async {
    final postId = int.tryParse(match['postId']?.toString() ?? '');
    final peerUserId = int.tryParse(match['userId']?.toString() ?? '');
    if (postId == null || postId <= 0) return;
    try {
      final chatId = await _contactUseCase(postId);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RoommateChatPage(
            chatId: chatId,
            title: match['name']?.toString() ?? 'Etudiant',
            peerUserId: peerUserId,
            peerName: match['name']?.toString(),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Espace Colocation'),
        actions: [
          IconButton(
            onPressed: _load,
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openPublish,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Publier une annonce'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _studentOnlyAccess
          ? const Center(
              child: Padding(
                padding: AppSpacingInsets.symmetric(horizontal: 24),
                child: Text(
                  "L'espace colocation est disponible uniquement pour les comptes étudiants.",
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const AppSpacingInsets.symmetric(horizontal: 24),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const AppTextStyles.style(color: AppColors.error),
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const AppSpacingInsets.fromLTRB(16, 14, 16, 92),
                children: [
                  _MyPostsSection(
                    posts: _myPosts,
                    onEdit: _openEdit,
                    onDelete: _requestDelete,
                  ),
                  const SizedBox(height: 14),
                  AnimatedBuilder(
                    animation: _matchingProvider,
                    builder: (context, _) {
                      final items = _matchingProvider.matches
                          .whereType<Map<String, dynamic>>()
                          .toList();
                      return _SuggestionsSection(
                        isLoading: _matchingProvider.isLoading,
                        items: items,
                        onRefresh: () =>
                            _matchingProvider.fetchMatches(forceRefresh: true),
                        onOpenProfile: _openMatchedProfile,
                        onContact: _contactMatchedUser,
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  if (_posts.isEmpty)
                    const Padding(
                      padding: AppSpacingInsets.only(top: 40),
                      child: Center(
                        child: Text('Aucune annonce colocation pour le moment'),
                      ),
                    )
                  else
                    ..._posts.map(
                      (post) => Padding(
                        padding: const AppSpacingInsets.only(bottom: 12),
                        child: _PostCard(
                          post: post,
                          onTap: () => _openDetails(post),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _MyPostsSection extends StatelessWidget {
  const _MyPostsSection({
    required this.posts,
    required this.onEdit,
    required this.onDelete,
  });

  final List<ColocationPost> posts;
  final Future<void> Function(ColocationPost) onEdit;
  final Future<void> Function(ColocationPost) onDelete;

  String _statusLabel(ColocationPost post) {
    switch (post.moderationAction) {
      case 'update':
        return 'Modification en attente';
      case 'delete':
        return 'Suppression en attente';
      default:
        break;
    }
    switch (post.status.toLowerCase()) {
      case 'active':
        return 'Active';
      case 'rejected':
        return 'Refusée';
      default:
        return 'En attente';
    }
  }

  Color _statusColor(ColocationPost post) {
    if (post.moderationAction == 'update' ||
        post.moderationAction == 'delete') {
      return AppColors.hexFFF59E0B;
    }
    switch (post.status.toLowerCase()) {
      case 'active':
        return AppColors.hexFF16A34A;
      case 'rejected':
        return AppColors.error;
      default:
        return AppColors.hexFFF59E0B;
    }
  }

  String _actionHelp(ColocationPost post) {
    switch (post.moderationAction) {
      case 'update':
        return 'Ta modification attend la validation admin.';
      case 'delete':
        return 'Ta demande de suppression attend la validation admin.';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Mes annonces',
            style: AppTextStyles.style(
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 10),
          if (posts.isEmpty)
            const Text(
              'Aucune annonce personnelle pour le moment',
              style: AppTextStyles.style(color: AppColors.textGrey),
            )
          else
            ...posts.map((post) {
              final isActionPending =
                  post.moderationAction == 'update' ||
                  post.moderationAction == 'delete';
              final help = _actionHelp(post);
              return Padding(
                padding: const AppSpacingInsets.only(bottom: 10),
                child: Container(
                  padding: const AppSpacingInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.hexFFF7F9FC,
                    borderRadius: AppRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              post.logementType,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const AppTextStyles.style(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Container(
                            padding: const AppSpacingInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _statusColor(post),
                              borderRadius: AppRadius.circular(999),
                            ),
                            child: Text(
                              _statusLabel(post),
                              style: const AppTextStyles.style(
                                color: AppColors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${post.city} • ${post.budget.toStringAsFixed(0)} DT',
                        style: const AppTextStyles.style(
                          color: AppColors.textGrey,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (help.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          help,
                          style: const AppTextStyles.style(
                            color: AppColors.hexFFF59E0B,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: isActionPending
                                  ? null
                                  : () => onEdit(post),
                              icon: const Icon(Icons.edit_outlined, size: 17),
                              label: const Text('Modifier'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: isActionPending
                                  ? null
                                  : () => onDelete(post),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                side: const BorderSide(
                                  color: AppColors.hexFFFCA5A5,
                                ),
                              ),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 17,
                              ),
                              label: const Text('Supprimer'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _SuggestionsSection extends StatelessWidget {
  const _SuggestionsSection({
    required this.isLoading,
    required this.items,
    required this.onRefresh,
    required this.onOpenProfile,
    required this.onContact,
  });

  final bool isLoading;
  final List<Map<String, dynamic>> items;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Map<String, dynamic>) onOpenProfile;
  final Future<void> Function(Map<String, dynamic>) onContact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Suggestions pour toi 🔥',
                  style: AppTextStyles.style(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => onRefresh(),
                tooltip: 'Rafraichir les suggestions',
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          if (isLoading)
            const Padding(
              padding: AppSpacingInsets.only(top: 10, bottom: 6),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (items.isEmpty)
            const Padding(
              padding: AppSpacingInsets.only(top: 6),
              child: Text(
                'Aucun colocataire compatible pour le moment',
                style: AppTextStyles.style(color: AppColors.textGrey),
              ),
            )
          else
            ...items.map(
              (item) => Padding(
                padding: const AppSpacingInsets.only(top: 8),
                child: _SuggestionCard(
                  match: item,
                  onOpenProfile: () => onOpenProfile(item),
                  onContact: () => onContact(item),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.match,
    required this.onOpenProfile,
    required this.onContact,
  });

  final Map<String, dynamic> match;
  final VoidCallback onOpenProfile;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    final name = match['name']?.toString() ?? 'Etudiant';
    final city = match['city']?.toString() ?? '';
    final score = int.tryParse(match['score']?.toString() ?? '') ?? 0;
    final budget = double.tryParse(match['budget']?.toString() ?? '') ?? 0;
    final adviceStatus = match['adviceStatus']?.toString() ?? '';
    final adviceText = match['adviceText']?.toString() ?? '';
    final adviceColor = adviceStatus == 'recommended'
        ? AppColors.hexFF15803D
        : adviceStatus == 'caution'
        ? AppColors.hexFFB36B00
        : AppColors.hexFFB91C1C;

    return Container(
      padding: const AppSpacingInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.hexFFF7F9FC,
        borderRadius: AppRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: const AppTextStyles.style(
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$city • ${budget.toStringAsFixed(0)}dt',
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const AppSpacingInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: AppColors.hexFFEFF6FF,
              borderRadius: AppRadius.circular(999),
            ),
            child: Text(
              'Compatibilite: $score%',
              style: const AppTextStyles.style(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          if (adviceText.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              adviceText,
              style: AppTextStyles.style(
                color: adviceColor,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onOpenProfile,
                  child: const Text('Voir profil'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: onContact,
                  child: const Text('Contacter'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post, required this.onTap});

  final ColocationPost post;
  final VoidCallback onTap;

  String _genderLabel(String value) {
    switch (value) {
      case 'male':
        return 'Homme';
      case 'female':
        return 'Femme';
      default:
        return 'Mixte';
    }
  }

  @override
  Widget build(BuildContext context) {
    final coverImage = post.imageUrls.isNotEmpty ? post.imageUrls.first : null;
    return Material(
      color: AppColors.white,
      borderRadius: AppRadius.circular(16),
      child: InkWell(
        borderRadius: AppRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const AppSpacingInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: AppRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (coverImage != null) ...[
                ClipRRect(
                  borderRadius: AppRadius.circular(12),
                  child: _PostImage(
                    source: coverImage,
                    width: double.infinity,
                    height: 170,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  const CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.hexFFEFF6FF,
                    child: Icon(Icons.person, color: AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      post.name,
                      style: const AppTextStyles.style(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.hint,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${post.city} • ${post.budget.toStringAsFixed(0)} DT • ${post.logementType}',
                style: const AppTextStyles.style(
                  color: AppColors.textGrey,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                post.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const AppTextStyles.style(height: 1.35),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  _MiniChip(
                    icon: Icons.people_alt_outlined,
                    text: _genderLabel(post.gender),
                  ),
                  _MiniChip(icon: Icons.self_improvement, text: post.lifestyle),
                  _MiniChip(
                    icon: Icons.smoke_free_outlined,
                    text: post.smoker ? 'Fumeur' : 'Non fumeur',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostImage extends StatelessWidget {
  const _PostImage({
    required this.source,
    required this.width,
    required this.height,
  });

  final String source;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (source.startsWith('data:image/')) {
      final comma = source.indexOf(',');
      if (comma > 0 && comma < source.length - 1) {
        try {
          final bytes = base64Decode(source.substring(comma + 1));
          return Image.memory(
            bytes,
            width: width,
            height: height,
            fit: BoxFit.cover,
          );
        } catch (_) {}
      }
    }
    return Image.network(
      source,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Container(
        width: width,
        height: height,
        color: AppColors.hexFFF1F5F9,
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.hexFF64748B,
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: AppRadius.circular(10),
        color: AppColors.hexFFF7F9FC,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.hexFF64748B),
          const SizedBox(width: 6),
          Text(
            text,
            style: const AppTextStyles.style(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.hexFF334155,
            ),
          ),
        ],
      ),
    );
  }
}
