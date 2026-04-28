import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/model/chat/domain/entities/chat_models.dart';

class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({
    super.key,
    required this.userId,
    required this.conversationId,
    required this.reviewedUserId,
    required this.profileType,
  });

  final int userId;
  final int conversationId;
  final int reviewedUserId;
  final String profileType;

  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  final _fetchPublicProfileByUserIdUseCase =
      InjectionContainer.I.chat.fetchPublicProfileByUserIdUseCase;
  final _fetchUserReviewsUseCase = InjectionContainer.I.chat.fetchUserReviewsUseCase;
  final _fetchMyUserReviewUseCase =
      InjectionContainer.I.chat.fetchMyUserReviewUseCase;
  final _createUserReviewUseCase =
      InjectionContainer.I.chat.createUserReviewUseCase;
  final _updateUserReviewUseCase =
      InjectionContainer.I.chat.updateUserReviewUseCase;

  bool _isLoading = true;
  String? _errorMessage;
  PublicProfileSummary? _profile;
  UserReviewCollection? _reviews;
  UserReviewSummary? _myExistingReview;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await _fetchPublicProfileByUserIdUseCase(
        widget.userId,
        profileType: widget.profileType,
      );
      final targetUserId = profile.userId > 0
          ? profile.userId
          : widget.reviewedUserId;
      final reviews = await _fetchUserReviewsUseCase(targetUserId);
      final myExistingReview = await _fetchMyUserReviewUseCase(
        reviewedUserId: targetUserId,
        conversationId: widget.conversationId,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _reviews = reviews;
        _myExistingReview = myExistingReview;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = ErrorFormatter.message(error);
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _rateUser() async {
    int rating = _myExistingReview?.rating ?? 5;
    final commentController = TextEditingController(
      text: _myExistingReview?.comment ?? '',
    );

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: AppSpacingInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Center(
                    child: SizedBox(width: 56, child: Divider(thickness: 4)),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Laisser un avis',
                    style: AppTextStyles.style(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (_myExistingReview != null) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Tu as déjà laissé une note. Tu peux la modifier ici.',
                      style: AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final star = index + 1;
                      return IconButton(
                        onPressed: () => setModalState(() => rating = star),
                        icon: Icon(
                          star <= rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: AppColors.amber,
                          size: 34,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: commentController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Commentaire optionnel',
                      border: OutlineInputBorder(
                        borderRadius: AppRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(
                        _myExistingReview == null ? 'Publier' : 'Modifier',
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirmed != true) {
      commentController.dispose();
      return;
    }

    try {
      if (_myExistingReview == null) {
        await _createUserReviewUseCase(
          reviewedUserId: _profile?.userId ?? widget.reviewedUserId,
          conversationId: widget.conversationId,
          rating: rating,
          comment: commentController.text,
        );
      } else {
        await _updateUserReviewUseCase(
          reviewId: _myExistingReview!.id,
          rating: rating,
          comment: commentController.text,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _myExistingReview == null
                ? 'Avis envoyé avec succès'
                : 'Avis modifié avec succès',
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    } finally {
      commentController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Profil public'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(child: Text(_errorMessage!))
          : _profile == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const AppSpacingInsets.all(18),
              children: [
                _ProfileHeader(profile: _profile!, reviews: _reviews),
                const SizedBox(height: 18),
                if ((_profile!.bio ?? '').trim().isNotEmpty)
                  _InfoCard(title: 'Bio', value: _profile!.bio!),
                if ((_profile!.email ?? '').trim().isNotEmpty)
                  _InfoCard(title: 'Email', value: _profile!.email!),
                if ((_profile!.phone ?? '').trim().isNotEmpty)
                  _InfoCard(title: 'Téléphone', value: _profile!.phone!),
                if ((_profile!.address ?? '').trim().isNotEmpty)
                  _InfoCard(title: 'Adresse', value: _profile!.address!),
                if ((_profile!.city ?? '').trim().isNotEmpty)
                  _InfoCard(title: 'Ville', value: _profile!.city!),
                if ((_profile!.university ?? '').trim().isNotEmpty)
                  _InfoCard(title: 'Université', value: _profile!.university!),
                if ((_profile!.agencyName ?? '').trim().isNotEmpty)
                  _InfoCard(title: 'Agence', value: _profile!.agencyName!),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: _rateUser,
                  icon: const Icon(Icons.star_rate_rounded),
                  label: Text(
                    _myExistingReview == null
                        ? 'Noter cet utilisateur'
                        : 'Modifier ma note',
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Avis reçus',
                  style: AppTextStyles.style(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 12),
                if ((_reviews?.reviews ?? const []).isEmpty)
                  const Text('Aucun avis pour le moment.')
                else
                  ..._reviews!.reviews.map(
                    (review) => _ReviewCard(review: review),
                  ),
              ],
            ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile, required this.reviews});

  final PublicProfileSummary profile;
  final UserReviewCollection? reviews;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const AppSpacingInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(24),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: AppColors.hexFFE8EEFF,
            backgroundImage: profile.avatarUrl != null
                ? NetworkImage(profile.avatarUrl!)
                : null,
            child: profile.avatarUrl == null
                ? Text(
                    profile.displayName.isNotEmpty
                        ? profile.displayName.substring(0, 1).toUpperCase()
                        : 'U',
                    style: const AppTextStyles.style(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 24,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          Text(
            profile.displayName,
            style: const AppTextStyles.style(
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            profile.type == 'owner' ? 'Propriétaire' : 'Etudiant',
            style: const AppTextStyles.style(color: AppColors.textGrey),
          ),
          const SizedBox(height: 12),
          if (reviews?.averageRating != null) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final average = reviews!.averageRating!;
                return Icon(
                  index < average.round()
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: AppColors.amber,
                  size: 22,
                );
              }),
            ),
            const SizedBox(height: 8),
            Text(
              '${reviews!.averageRating!.toStringAsFixed(1)} / 5 (${reviews!.totalReviews} avis)',
              style: const AppTextStyles.style(fontWeight: FontWeight.w700),
            ),
          ] else
            const Text(
              'Pas encore d’avis',
              style: AppTextStyles.style(fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const AppSpacingInsets.only(bottom: 12),
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const AppTextStyles.style(color: AppColors.textGrey),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const AppTextStyles.style(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final UserReviewSummary review;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const AppSpacingInsets.only(bottom: 12),
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: AppRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                review.authorName,
                style: const AppTextStyles.style(fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              Text('${review.rating}/5'),
            ],
          ),
          if ((review.comment ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(review.comment!),
          ],
        ],
      ),
    );
  }
}
