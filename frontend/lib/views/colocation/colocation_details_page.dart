import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/views/colocation/roommate_chat_page.dart';

class ColocationDetailsPage extends StatefulWidget {
  const ColocationDetailsPage({super.key, required this.postId});

  final int postId;

  @override
  State<ColocationDetailsPage> createState() => _ColocationDetailsPageState();
}

class _ColocationDetailsPageState extends State<ColocationDetailsPage> {
  final _fetchDetailsUseCase =
      InjectionContainer.I.colocation.fetchColocationPostDetailsUseCase;
  final _contactUseCase =
      InjectionContainer.I.colocation.contactColocationPostUseCase;
  final _fetchPublicProfileByUserIdUseCase =
      InjectionContainer.I.chat.fetchPublicProfileByUserIdUseCase;

  bool _loading = true;
  bool _contacting = false;
  String? _error;
  ColocationPost? _post;
  String? _authorAvatarUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final post = await _fetchDetailsUseCase(widget.postId);
      String? authorAvatarUrl;
      if (post.userId > 0) {
        try {
          final profile = await _fetchPublicProfileByUserIdUseCase(
            post.userId,
            profileType: 'student',
          );
          authorAvatarUrl = profile.avatarUrl;
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _post = post;
        _authorAvatarUrl = authorAvatarUrl;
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
  }

  Future<void> _contact() async {
    final post = _post;
    if (post == null || _contacting) return;
    setState(() => _contacting = true);
    try {
      final chatId = await _contactUseCase(post.id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RoommateChatPage(
            chatId: chatId,
            title: post.name,
            peerUserId: post.userId,
            peerName: post.name,
          ),
        ),
      );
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _contacting = false);
    }
  }

  String _genderLabel(String value) {
    switch (value) {
      case 'male':
        return 'Homme uniquement';
      case 'female':
        return 'Femme uniquement';
      default:
        return 'Mixte';
    }
  }

  String _lifestyleLabel(String value) {
    switch (value) {
      case 'sociable':
        return 'Sociable';
      case 'fetard':
        return 'Fêtard';
      default:
        return 'Calme';
    }
  }

  String _logementLabel(String value) {
    switch (value) {
      case 'studio':
        return 'Studio';
      case 'appartement':
        return 'Appartement';
      case 'chambre':
        return 'Chambre';
      default:
        return 'Colocation';
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = _post;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        title: const Text('Colocation'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : post == null
          ? const Center(child: Text('Annonce introuvable'))
          : SingleChildScrollView(
              padding: const AppSpacingInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (post.imageUrls.isNotEmpty) ...[
                    _ColocationGallery(imageUrls: post.imageUrls),
                    const SizedBox(height: 16),
                  ],
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: AppColors.hexFFEFF6FF,
                        backgroundImage:
                            (_authorAvatarUrl ?? '').trim().isNotEmpty
                            ? NetworkImage(_authorAvatarUrl!)
                            : null,
                        child: (_authorAvatarUrl ?? '').trim().isEmpty
                            ? const Icon(
                                Icons.person_rounded,
                                size: 34,
                                color: AppColors.primary,
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              post.name,
                              style: const AppTextStyles.style(
                                fontWeight: FontWeight.w800,
                                fontSize: 26,
                                color: AppColors.hexFF1F2937,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Étudiant',
                              style: AppTextStyles.style(
                                color: AppColors.textGrey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'À propos de moi',
                    style: AppTextStyles.style(
                      fontWeight: FontWeight.w800,
                      fontSize: 23,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    post.description,
                    style: const AppTextStyles.style(
                      height: 1.4,
                      color: AppColors.hexFF1F2937,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _detailRow(
                    Icons.location_on_outlined,
                    'Ville souhaitée',
                    post.city,
                  ),
                  _detailRow(
                    Icons.wallet_travel_outlined,
                    'Budget mensuel',
                    '${post.budget.toStringAsFixed(0)} DT',
                  ),
                  _detailRow(
                    Icons.home_outlined,
                    'Type de logement',
                    _logementLabel(post.logementType),
                  ),
                  _detailRow(
                    Icons.people_alt_outlined,
                    'Préférences',
                    _genderLabel(post.gender),
                  ),
                  _detailRow(
                    Icons.sentiment_satisfied_alt_outlined,
                    'Style de vie',
                    _lifestyleLabel(post.lifestyle),
                  ),
                  _detailRow(
                    Icons.smoke_free_outlined,
                    'Fumeur',
                    post.smoker ? 'Oui' : 'Non',
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _contacting ? null : _contact,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.circular(12),
                        ),
                      ),
                      icon: _contacting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Icon(Icons.chat_bubble_outline_rounded),
                      label: const Text(
                        'Contacter',
                        style: AppTextStyles.style(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const AppSpacingInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: AppColors.hexFF64748B, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const AppTextStyles.style(
                color: AppColors.hexFF475569,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: const AppTextStyles.style(
              color: AppColors.hexFF1F2937,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ColocationImage extends StatelessWidget {
  const _ColocationImage({
    required this.source,
    required this.width,
    required this.height,
    this.fit = BoxFit.cover,
  });

  final String source;
  final double width;
  final double height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (source.startsWith('data:image/')) {
      final comma = source.indexOf(',');
      if (comma > 0 && comma < source.length - 1) {
        try {
          final bytes = base64Decode(source.substring(comma + 1));
          return Image.memory(bytes, width: width, height: height, fit: fit);
        } catch (_) {}
      }
    }
    return Image.network(
      source,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => Container(
        width: width,
        height: height,
        color: AppColors.hexFFF1F5F9,
        alignment: Alignment.center,
        child: const Icon(Icons.image_not_supported_outlined, color: AppColors.hexFF64748B),
      ),
    );
  }
}

class _ColocationGallery extends StatefulWidget {
  const _ColocationGallery({required this.imageUrls});

  final List<String> imageUrls;

  @override
  State<_ColocationGallery> createState() => _ColocationGalleryState();
}

class _ColocationGalleryState extends State<_ColocationGallery> {
  late final PageController _pageController;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openViewer(int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ColocationFullscreenViewer(
          imageUrls: widget.imageUrls,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 220,
          child: ClipRRect(
            borderRadius: AppRadius.circular(14),
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.imageUrls.length,
              onPageChanged: (value) => setState(() => _index = value),
              itemBuilder: (context, i) => GestureDetector(
                onTap: () => _openViewer(i),
                child: _ColocationImage(
                  source: widget.imageUrls[i],
                  width: double.infinity,
                  height: 220,
                ),
              ),
            ),
          ),
        ),
        if (widget.imageUrls.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              widget.imageUrls.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const AppSpacingInsets.symmetric(horizontal: 3),
                height: 6,
                width: i == _index ? 18 : 6,
                decoration: BoxDecoration(
                  color: i == _index ? AppColors.primary : AppColors.hexFFD1D5DB,
                  borderRadius: AppRadius.circular(999),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ColocationFullscreenViewer extends StatefulWidget {
  const _ColocationFullscreenViewer({
    required this.imageUrls,
    required this.initialIndex,
  });

  final List<String> imageUrls;
  final int initialIndex;

  @override
  State<_ColocationFullscreenViewer> createState() =>
      _ColocationFullscreenViewerState();
}

class _ColocationFullscreenViewerState extends State<_ColocationFullscreenViewer> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.black,
      appBar: AppBar(
        backgroundColor: AppColors.black,
        iconTheme: const IconThemeData(color: AppColors.white),
        title: Text(
          '${_index + 1}/${widget.imageUrls.length}',
          style: const AppTextStyles.style(
            color: AppColors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.imageUrls.length,
        onPageChanged: (value) => setState(() => _index = value),
        itemBuilder: (context, i) {
          return Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: _ColocationImage(
                source: widget.imageUrls[i],
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.contain,
              ),
            ),
          );
        },
      ),
    );
  }
}
