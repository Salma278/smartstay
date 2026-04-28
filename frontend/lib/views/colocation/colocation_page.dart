import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';

class ColocationPage extends StatefulWidget {
  const ColocationPage({super.key});

  @override
  State<ColocationPage> createState() => _ColocationPageState();
}

class _ColocationPageState extends State<ColocationPage> {
  final _fetchPostsUseCase =
      InjectionContainer.I.colocation.fetchColocationPostsUseCase;

  bool _loading = true;
  String? _error;
  List<ColocationPost> _posts = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/colocation',
    );
    if (!allowed) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final posts = await _fetchPostsUseCase();
      if (!mounted) return;
      setState(() => _posts = posts);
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
  }

  Future<void> _openPublish() async {
    final published = await Navigator.of(
      context,
    ).pushNamed('/colocation/publish');
    if (published == true && mounted) {
      await _load();
    }
  }

  Future<void> _openDetails(ColocationPost post) async {
    await Navigator.of(context).pushNamed('/colocation/${post.id}');
    if (mounted) {
      await _load();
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
              child: ListView.builder(
                padding: const AppSpacingInsets.fromLTRB(16, 14, 16, 92),
                itemCount: _posts.isEmpty ? 1 : _posts.length,
                itemBuilder: (context, index) {
                  if (_posts.isEmpty) {
                    return const Padding(
                      padding: AppSpacingInsets.only(top: 40),
                      child: Center(
                        child: Text('Aucune annonce colocation pour le moment'),
                      ),
                    );
                  }
                  final post = _posts[index];
                  return Padding(
                    padding: const AppSpacingInsets.only(bottom: 12),
                    child: _PostCard(
                      post: post,
                      onTap: () => _openDetails(post),
                    ),
                  );
                },
              ),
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
