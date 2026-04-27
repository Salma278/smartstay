import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/utils/error_formatter.dart';
import 'package:smartstay/model/logement/domain/usecases/fetch_my_listings_use_case.dart';
import 'package:smartstay/model/logement/domain/usecases/request_delete_listing_use_case.dart';
import 'package:smartstay/model/logement/domain/usecases/update_owner_listing_use_case.dart';

class MyLogementsPage extends StatefulWidget {
  const MyLogementsPage({super.key});

  @override
  State<MyLogementsPage> createState() => _MyLogementsPageState();
}

class _MyLogementsPageState extends State<MyLogementsPage> {
  final _repository = InjectionContainer.I.ownerListingRepository;
  late final FetchMyListingsUseCase _fetchMyListingsUseCase =
      FetchMyListingsUseCase(_repository);
  late final UpdateOwnerListingUseCase _updateOwnerListingUseCase =
      UpdateOwnerListingUseCase(_repository);
  late final RequestDeleteListingUseCase _requestDeleteListingUseCase =
      RequestDeleteListingUseCase(_repository);
  final TextEditingController _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _fetchMyListingsUseCase();
      if (!mounted) return;
      setState(() {
        _items = result;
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

  List<Map<String, dynamic>> get _filtered {
    final query = _searchCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return _items;
    return _items.where((item) {
      final title = (item['title'] ?? '').toString().toLowerCase();
      final city = (item['city'] ?? '').toString().toLowerCase();
      return title.contains(query) || city.contains(query);
    }).toList();
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final titleCtrl = TextEditingController(
      text: (item['title'] ?? '').toString(),
    );
    final cityCtrl = TextEditingController(
      text: (item['city'] ?? '').toString(),
    );
    final priceCtrl = TextEditingController(
      text: (item['price'] ?? '').toString(),
    );
    final descCtrl = TextEditingController(
      text: (item['description'] ?? '').toString(),
    );
    String details = (item['details'] ?? 'appartement')
        .toString()
        .toLowerCase();
    if (!['studio', 'appartement', 'colocation'].contains(details)) {
      details = 'appartement';
    }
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
                children: [
                  TextFormField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Titre'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Titre requis' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'Ville'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Ville requise' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Prix'),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').trim());
                      if (n == null || n <= 0) return 'Prix invalide';
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: details,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(value: 'studio', child: Text('Studio')),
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
                    controller: descCtrl,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Description'),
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
            FilledButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    if (shouldSave != true || !mounted) return;
    try {
      await _updateOwnerListingUseCase(
        UpdateOwnerListingInput(
          logementId: int.tryParse(item['id'].toString()) ?? 0,
          data: {
            'title': titleCtrl.text.trim(),
            'city': cityCtrl.text.trim(),
            'location': cityCtrl.text.trim(),
            'price': double.parse(priceCtrl.text.trim()),
            'description': descCtrl.text.trim(),
            'details': details,
          },
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Logement modifié (validation admin en attente)'),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ErrorFormatter.message(error))));
    }
  }

  Future<void> _deleteRequest(Map<String, dynamic> item) async {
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
      final result = await _requestDeleteListingUseCase(
        RequestDeleteListingInput(
          logementId: int.tryParse(item['id'].toString()) ?? 0,
          reason: payload['reason'] ?? '',
          customReason: payload['customReason'],
        ),
      );
      if (!mounted) return;
      final mode = (result['mode'] ?? 'review_required').toString();
      final message = mode == 'direct_deleted'
          ? 'Logement supprimé directement'
          : '✔ Demande envoyée\n⏳ En attente de validation admin';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      await _load();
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
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Rechercher...',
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
                : _filtered.isEmpty
                ? const Center(child: Text('Aucun logement trouvé'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
                    itemCount: _filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) {
                      final item = _filtered[index];
                      final title = (item['title'] ?? 'Logement').toString();
                      final city = (item['city'] ?? 'Ville inconnue')
                          .toString();
                      final price = (item['price'] ?? '-').toString();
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
                            Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                                color: AppColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 6),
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
                                  onPressed: () => _edit(item),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Modifier'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _deleteRequest(item),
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
              child: SizedBox(width: 52, child: Divider(thickness: 4)),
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
                  hintText: 'Précise la raison...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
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
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Envoyer la demande',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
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
