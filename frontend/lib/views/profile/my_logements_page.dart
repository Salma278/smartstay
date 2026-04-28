import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/logement/domain/usecases/fetch_my_listings_use_case.dart';
import 'package:smartstay/model/logement/domain/usecases/request_delete_listing_use_case.dart';
import 'package:smartstay/model/logement/domain/usecases/update_owner_listing_use_case.dart';

class MyLogementsPage extends StatefulWidget {
  MyLogementsPage({
    super.key,
    FetchMyListingsUseCase? fetchMyListingsUseCase,
    UpdateOwnerListingUseCase? updateOwnerListingUseCase,
    RequestDeleteListingUseCase? requestDeleteListingUseCase,
  }) : _fetchMyListingsUseCase =
           fetchMyListingsUseCase ??
           InjectionContainer.I.ownerListing.fetchMyListingsUseCase,
       _updateOwnerListingUseCase =
           updateOwnerListingUseCase ??
           InjectionContainer.I.ownerListing.updateOwnerListingUseCase,
       _requestDeleteListingUseCase =
           requestDeleteListingUseCase ??
           InjectionContainer.I.ownerListing.requestDeleteListingUseCase;

  final FetchMyListingsUseCase _fetchMyListingsUseCase;
  final UpdateOwnerListingUseCase _updateOwnerListingUseCase;
  final RequestDeleteListingUseCase _requestDeleteListingUseCase;

  @override
  State<MyLogementsPage> createState() => _MyLogementsPageState();
}

class _MyLogementsPageState extends State<MyLogementsPage> {
  final TextEditingController _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _allItems = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filteredItems {
    final search = _searchCtrl.text.trim().toLowerCase();
    if (search.isEmpty) return _allItems;
    return _allItems.where((item) {
      final title = (item['title'] ?? '').toString().toLowerCase();
      final city = (item['city'] ?? '').toString().toLowerCase();
      final location = (item['location'] ?? '').toString().toLowerCase();
      return title.contains(search) ||
          city.contains(search) ||
          location.contains(search);
    }).toList();
  }

  Future<void> _loadItems() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final items = await widget._fetchMyListingsUseCase();
      if (!mounted) return;
      setState(() {
        _allItems = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = ErrorFormatter.message(error);
        _loading = false;
      });
    }
  }

  Future<void> _editItem(Map<String, dynamic> item) async {
    try {
      final titleCtrl = TextEditingController(
        text: (item['title'] ?? '').toString(),
      );
      final cityCtrl = TextEditingController(
        text: (item['city'] ?? '').toString(),
      );
      final priceCtrl = TextEditingController(
        text: (item['price'] ?? '').toString(),
      );
      final descriptionCtrl = TextEditingController(
        text: (item['description'] ?? '').toString(),
      );
      String details = (item['details'] ?? 'appartement')
          .toString()
          .toLowerCase();
      if (!['studio', 'appartement', 'colocation'].contains(details)) {
        details = 'appartement';
      }
      final selectedImages = <PickedImageData>[];
      final currentImageUrls = _resolveImageUrls(item);

      final formKey = GlobalKey<FormState>();
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModalState) => AlertDialog(
            title: const Text('Modifier logement'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 140,
                      child: selectedImages.isNotEmpty
                          ? SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: List.generate(selectedImages.length, (
                                  index,
                                ) {
                                  final image = selectedImages[index];
                                  return Padding(
                                    padding: EdgeInsets.only(
                                      right: index == selectedImages.length - 1
                                          ? 0
                                          : 8,
                                    ),
                                    child: Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          child: Image.memory(
                                            image.bytes,
                                            width: 190,
                                            height: 140,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        Positioned(
                                          top: 6,
                                          right: 6,
                                          child: InkWell(
                                            onTap: () {
                                              setModalState(
                                                () => selectedImages.removeAt(
                                                  index,
                                                ),
                                              );
                                            },
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            child: Container(
                                              padding: const EdgeInsets.all(4),
                                              decoration: const BoxDecoration(
                                                color: Colors.black54,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.close_rounded,
                                                color: Colors.white,
                                                size: 16,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ),
                            )
                          : (currentImageUrls.isNotEmpty
                                ? SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: List.generate(
                                        currentImageUrls.length,
                                        (index) {
                                          return Padding(
                                            padding: EdgeInsets.only(
                                              right:
                                                  index ==
                                                      currentImageUrls.length -
                                                          1
                                                  ? 0
                                                  : 8,
                                            ),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              child: Image.network(
                                                currentImageUrls[index],
                                                width: 190,
                                                height: 140,
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stackTrace,
                                                    ) => SizedBox(
                                                      width: 190,
                                                      child:
                                                          _photoPlaceholder(),
                                                    ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  )
                                : _photoPlaceholder()),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await pickMultipleImages();
                        if (picked.isEmpty) return;
                        setModalState(() => selectedImages.addAll(picked));
                      },
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Ajouter des photos'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 44),
                        side: const BorderSide(color: AppColors.surfaceBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    if (selectedImages.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () =>
                            setModalState(() => selectedImages.clear()),
                        icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                        label: const Text('Retirer la sélection'),
                      ),
                    ],
                    const SizedBox(height: 2),
                    const Text(
                      'Tu peux sélectionner plusieurs photos (2, 3 ou plus).',
                      style: TextStyle(
                        color: AppColors.textGrey,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: titleCtrl,
                      decoration: _fieldDecoration(
                        label: 'Titre',
                        icon: Icons.title_rounded,
                      ),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Titre requis' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: cityCtrl,
                      decoration: _fieldDecoration(
                        label: 'Ville',
                        icon: Icons.location_city_outlined,
                      ),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Ville requise' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: _fieldDecoration(
                        label: 'Prix',
                        icon: Icons.payments_outlined,
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Prix invalide';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: details,
                      decoration: _fieldDecoration(
                        label: 'Type',
                        icon: Icons.home_work_outlined,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'studio',
                          child: Text('Studio'),
                        ),
                        DropdownMenuItem(
                          value: 'appartement',
                          child: Text('Appartement'),
                        ),
                        DropdownMenuItem(
                          value: 'colocation',
                          child: Text('Colocation'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setModalState(() => details = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: descriptionCtrl,
                      minLines: 2,
                      maxLines: 4,
                      decoration: _fieldDecoration(
                        label: 'Description',
                        icon: Icons.description_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Les modifications seront validées par un admin avant publication.',
                      style: TextStyle(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler'),
              ),
              SizedBox(
                width: 170,
                child: FilledButton(
                  onPressed: () {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    Navigator.pop(ctx, true);
                  },
                  child: const Text('Enregistrer'),
                ),
              ),
            ],
          ),
        ),
      );

      if (shouldSave != true || !mounted) return;

      await widget._updateOwnerListingUseCase(
        UpdateOwnerListingInput(
          logementId: int.tryParse(item['id'].toString()) ?? 0,
          data: {
            'title': titleCtrl.text.trim(),
            'city': cityCtrl.text.trim(),
            'location': cityCtrl.text.trim(),
            'price': double.parse(priceCtrl.text.trim()),
            'description': descriptionCtrl.text.trim(),
            'details': details,
          },
          selectedImages: selectedImages,
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✔ Modifications envoyées\n⏳ En attente de validation'),
        ),
      );
      await _loadItems();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  InputDecoration _fieldDecoration({
    required String label,
    required IconData icon,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.surfaceBorder),
    );
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 18),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: AppColors.primary),
      ),
    );
  }

  Widget _photoPlaceholder() {
    return Container(
      color: const Color(0xFFF1F5F9),
      child: const Center(
        child: Icon(Icons.image_outlined, color: AppColors.textGrey, size: 34),
      ),
    );
  }

  List<String> _resolveImageUrls(Map<String, dynamic> item) {
    final dynamic rawImages = item['images'];
    final imageMaps = <Map<String, dynamic>>[];

    if (rawImages is List) {
      for (final entry in rawImages) {
        if (entry is Map<String, dynamic>) {
          imageMaps.add(entry);
        } else if (entry is Map) {
          imageMaps.add(Map<String, dynamic>.from(entry));
        }
      }
    }

    if (imageMaps.isEmpty) return const [];
    return imageMaps
        .map((entry) => entry['url']?.toString().trim() ?? '')
        .where((raw) => raw.isNotEmpty)
        .map((raw) {
          if (raw.startsWith('http://') || raw.startsWith('https://')) {
            return raw;
          }
          return '${AppSetting.baseUrl}${raw.startsWith('/') ? '' : '/'}$raw';
        })
        .toList();
  }

  Future<void> _requestDelete(Map<String, dynamic> item) async {
    final payload = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _DeleteReasonSheet(),
    );

    if (payload == null || !mounted) return;

    try {
      final result = await widget._requestDeleteListingUseCase(
        RequestDeleteListingInput(
          logementId: int.tryParse(item['id'].toString()) ?? 0,
          reason: payload['reason'] ?? '',
          customReason: payload['customReason'],
        ),
      );

      if (!mounted) return;
      final mode = (result['mode'] ?? 'review_required').toString();
      final message = mode == 'direct_deleted'
          ? 'Logement supprimé directement (aucune réservation active)'
          : '✔ Demande envoyée\n⏳ En attente de validation admin';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      await _loadItems();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Mes logements',
          style: TextStyle(
            color: AppColors.textDark,
            fontWeight: FontWeight.w800,
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.textDark),
        actions: [
          IconButton(
            onPressed: _loadItems,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Rechercher un logement...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.surfaceBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.surfaceBorder),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!, textAlign: TextAlign.center),
                    ),
                  )
                : _filteredItems.isEmpty
                ? const Center(child: Text('Aucun logement trouvé'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
                    itemCount: _filteredItems.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = _filteredItems[index];
                      final title = (item['title'] ?? 'Logement').toString();
                      final city = (item['city'] ?? 'Ville inconnue')
                          .toString();
                      final price = (item['price'] ?? '-').toString();
                      final status = (item['moderationStatus'] ?? 'pending')
                          .toString();
                      final hasPendingUpdate =
                          item['hasPendingUpdate'] == true ||
                          (item['ownerUpdateType']?.toString() == 'update' &&
                              item['ownerUpdateStatus']?.toString() ==
                                  'pending');

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.surfaceBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 18,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ),
                                _StatusChip(status: status),
                              ],
                            ),
                            const SizedBox(height: 6),
                            if (hasPendingUpdate)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFF59E0B,
                                  ).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Modification en attente',
                                  style: TextStyle(
                                    color: Color(0xFF92400E),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            Text(
                              '$city • $price TND',
                              style: const TextStyle(
                                color: AppColors.textGrey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: hasPendingUpdate
                                      ? null
                                      : () => _editItem(item),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    hasPendingUpdate
                                        ? 'En attente'
                                        : 'Modifier',
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _requestDelete(item),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFB91C1C),
                                    side: const BorderSide(
                                      color: Color(0xFFFCA5A5),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Supprimer'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    Color color;
    String label;
    switch (normalized) {
      case 'approved':
        color = const Color(0xFF166534);
        label = 'Approuvé';
        break;
      case 'rejected':
        color = const Color(0xFFB91C1C);
        label = 'Refusé';
        break;
      default:
        color = const Color(0xFFB45309);
        label = 'En attente';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _DeleteReasonSheet extends StatefulWidget {
  const _DeleteReasonSheet();

  @override
  State<_DeleteReasonSheet> createState() => _DeleteReasonSheetState();
}

class _DeleteReasonSheetState extends State<_DeleteReasonSheet> {
  static const reasons = [
    {
      'value': 'no_longer_renting',
      'label': 'Je ne veux plus louer ce logement',
    },
    {'value': 'price_changed', 'label': 'Prix incorrect ou changement'},
    {'value': 'already_occupied', 'label': 'Logement déjà occupé'},
    {'value': 'publication_issue', 'label': 'Problème avec la publication'},
    {
      'value': 'recreate_listing',
      'label': 'Je veux recréer une nouvelle annonce',
    },
    {'value': 'other', 'label': 'Autre'},
  ];

  String selectedReason = 'no_longer_renting';
  final TextEditingController customReasonCtrl = TextEditingController();

  @override
  void dispose() {
    customReasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showOther = selectedReason == 'other';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: SizedBox(width: 50, child: Divider(thickness: 4)),
            ),
            const SizedBox(height: 12),
            const Text(
              'Pourquoi veux-tu supprimer ce logement ?',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            RadioGroup<String>(
              groupValue: selectedReason,
              onChanged: (value) {
                if (value == null) return;
                setState(() => selectedReason = value);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: reasons
                    .map(
                      (entry) => RadioListTile<String>(
                        value: entry['value']!,
                        title: Text(entry['label']!),
                      ),
                    )
                    .toList(),
              ),
            ),
            if (showOther) ...[
              const SizedBox(height: 8),
              TextField(
                controller: customReasonCtrl,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Précise ta raison...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  final custom = customReasonCtrl.text.trim();
                  if (showOther && custom.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Le champ texte est obligatoire pour "Autre".',
                        ),
                      ),
                    );
                    return;
                  }

                  Navigator.of(
                    context,
                  ).pop({'reason': selectedReason, 'customReason': custom});
                },
                icon: const Icon(Icons.send_rounded, color: Colors.white),
                label: const Text(
                  'Envoyer la demande',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
