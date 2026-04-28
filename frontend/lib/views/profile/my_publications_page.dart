import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_image_attachment.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';

class MyPublicationsPage extends StatefulWidget {
  const MyPublicationsPage({super.key});

  @override
  State<MyPublicationsPage> createState() => _MyPublicationsPageState();
}

class _MyPublicationsPageState extends State<MyPublicationsPage> {
  final _fetchMyPostsUseCase =
      InjectionContainer.I.colocation.fetchMyColocationPostsUseCase;
  final _updatePostUseCase =
      InjectionContainer.I.colocation.updateColocationPostUseCase;
  final _deletePostUseCase =
      InjectionContainer.I.colocation.deleteColocationPostUseCase;

  bool _loading = true;
  String? _error;
  List<ColocationPost> _items = const [];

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
      final items = await _fetchMyPostsUseCase();
      if (!mounted) return;
      setState(() => _items = items);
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

  Future<void> _edit(ColocationPost post) async {
    final cityCtrl = TextEditingController(text: post.city);
    final budgetCtrl = TextEditingController(
      text: post.budget.toStringAsFixed(0),
    );
    final descCtrl = TextEditingController(text: post.description);
    String type = post.logementType;
    String gender = post.gender;
    bool smoker = post.smoker;
    String lifestyle = post.lifestyle;
    final selectedImages = <PickedImageData>[];
    bool clearPhotos = false;

    final formKey = GlobalKey<FormState>();
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Modifier publication'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'Ville'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Ville requise' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: budgetCtrl,
                    decoration: const InputDecoration(labelText: 'Budget'),
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      final value = int.tryParse((v ?? '').trim());
                      if (value == null || value <= 0) return 'Budget invalide';
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    decoration: const InputDecoration(
                      labelText: 'Type logement',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'studio', child: Text('Studio')),
                      DropdownMenuItem(
                        value: 'appartement',
                        child: Text('Appartement'),
                      ),
                      DropdownMenuItem(
                        value: 'chambre',
                        child: Text('Chambre'),
                      ),
                      DropdownMenuItem(
                        value: 'colocation',
                        child: Text('Colocation'),
                      ),
                    ],
                    onChanged: (v) =>
                        setModalState(() => type = v ?? 'colocation'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: gender,
                    decoration: const InputDecoration(labelText: 'Sexe'),
                    items: const [
                      DropdownMenuItem(value: 'male', child: Text('Homme')),
                      DropdownMenuItem(value: 'female', child: Text('Femme')),
                      DropdownMenuItem(value: 'mixed', child: Text('Mixte')),
                    ],
                    onChanged: (v) =>
                        setModalState(() => gender = v ?? 'mixed'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: lifestyle,
                    decoration: const InputDecoration(
                      labelText: 'Style de vie',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'calme', child: Text('Calme')),
                      DropdownMenuItem(
                        value: 'sociable',
                        child: Text('Sociable'),
                      ),
                      DropdownMenuItem(value: 'fetard', child: Text('Fêtard')),
                    ],
                    onChanged: (v) =>
                        setModalState(() => lifestyle = v ?? 'calme'),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: smoker,
                    onChanged: (v) => setModalState(() => smoker = v),
                    title: const Text('Fumeur'),
                  ),
                  TextFormField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                    minLines: 3,
                    maxLines: 5,
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Description requise' : null,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Les modifications seront envoyées pour validation admin.',
                    style: TextStyle(
                      color: AppColors.textGrey,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Photos actuelles: ${post.imageCount}',
                      style: const AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await pickMultipleImages();
                      if (picked.isEmpty) return;
                      setModalState(() {
                        clearPhotos = false;
                        for (final image in picked) {
                          if (selectedImages.length >= 8) break;
                          final exists = selectedImages.any(
                            (item) =>
                                item.fileName == image.fileName &&
                                item.bytes.length == image.bytes.length,
                          );
                          if (!exists) {
                            selectedImages.add(image);
                          }
                        }
                      });
                    },
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Ajouter ou modifier les photos'),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: clearPhotos,
                    onChanged: (value) {
                      setModalState(() {
                        clearPhotos = value;
                        if (value) {
                          selectedImages.clear();
                        }
                      });
                    },
                    title: const Text('Supprimer toutes les photos'),
                  ),
                  if (selectedImages.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Nouvelles photos (${selectedImages.length}/8)',
                        style: const AppTextStyles.style(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 84,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: selectedImages.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final image = selectedImages[index];
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: AppRadius.circular(10),
                                child: Image.memory(
                                  image.bytes,
                                  width: 84,
                                  height: 84,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: -6,
                                right: -6,
                                child: IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => setModalState(
                                    () => selectedImages.removeAt(index),
                                  ),
                                  icon: const Icon(
                                    Icons.cancel_rounded,
                                    color: AppColors.error,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Si tu sélectionnes de nouvelles photos, elles remplaceront les photos actuelles.',
                      style: AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    if (shouldSave != true || !mounted) return;

    try {
      await _updatePostUseCase(
        post.id,
        images: clearPhotos
            ? const []
            : selectedImages.isEmpty
            ? null
            : selectedImages
                  .map(
                    (item) => ColocationImageAttachment(
                      bytes: item.bytes,
                      fileName: item.fileName,
                      mimeType: item.mimeType,
                    ),
                  )
                  .toList(),
        city: cityCtrl.text.trim(),
        budget: budgetCtrl.text.trim(),
        logementType: type,
        description: descCtrl.text.trim(),
        gender: gender,
        smoker: smoker,
        lifestyle: lifestyle,
        status: post.status,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '✔ Modifications envoyées\n⏳ En attente de validation admin',
          ),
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

  Future<void> _delete(ColocationPost post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer publication'),
        content: const Text('Confirmer la suppression de cette publication ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await _deletePostUseCase(post.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Publication supprimée')));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Mes publications'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : _items.isEmpty
          ? const Center(child: Text('Aucune publication colocation'))
          : ListView.separated(
              padding: const AppSpacingInsets.all(16),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final post = _items[index];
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
                          Expanded(
                            child: Text(
                              post.city,
                              style: const AppTextStyles.style(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          _statusBadge(
                            post.status,
                            moderationAction: post.moderationAction,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${post.budget.toStringAsFixed(0)} DT • ${post.logementType}',
                        style: const AppTextStyles.style(
                          color: AppColors.textGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Photos: ${post.imageCount}',
                        style: const AppTextStyles.style(
                          color: AppColors.textGrey,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        post.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _edit(post),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Modifier'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _delete(post),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AppColors.error,
                              ),
                              label: const Text(
                                'Supprimer',
                                style: TextStyle(color: AppColors.error),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _statusBadge(String status, {String moderationAction = 'create'}) {
    final normalized = status.toLowerCase();
    final normalizedAction = moderationAction.toLowerCase();
    final isPendingUpdate =
        normalizedAction == 'update' || normalizedAction == 'delete';
    Color color;
    String label;
    switch (normalized) {
      case 'active':
        if (isPendingUpdate) {
          color = AppColors.hexFFF59E0B;
          label = 'En attente';
        } else {
          color = AppColors.hexFF16A34A;
          label = 'Validée';
        }
        break;
      case 'pending':
        color = AppColors.hexFFF59E0B;
        label = 'En attente';
        break;
      case 'rejected':
        color = AppColors.error;
        label = 'Refusée';
        break;
      default:
        color = AppColors.hexFF6B7280;
        label = normalized;
    }

    return Container(
      padding: const AppSpacingInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: AppRadius.circular(999),
        color: color.withValues(alpha: 0.12),
      ),
      child: Text(
        label,
        style: AppTextStyles.style(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
