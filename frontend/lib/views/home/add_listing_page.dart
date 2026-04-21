import 'package:flutter/material.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/views/home/api_owner_listing_repository.dart';
import 'package:smartstay/views/navigation/navigator_screen.dart';

import '../../core/constants/app_color.dart';

class AddListingPage extends StatefulWidget {
  const AddListingPage({super.key});

  @override
  State<AddListingPage> createState() => _AddListingPageState();
}

class _AddListingPageState extends State<AddListingPage> {
  final ApiOwnerListingRepository _listingRepository =
      ApiOwnerListingRepository();
  final _formOwnerKey = GlobalKey<FormState>();

  bool _loading = false;
  bool _availableNow = true;
  bool _smokingAllowed = false;
  bool _petsAllowed = false;

  final _titleCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController();
  final _roomsCtrl = TextEditingController();
  final _roommatesCtrl = TextEditingController();
  final _latitudeCtrl = TextEditingController();
  final _longitudeCtrl = TextEditingController();
  final _availableFromCtrl = TextEditingController();
  final _availableToCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _equipCtrl = TextEditingController();
  final _ruleCtrl = TextEditingController();

  String _type = 'Studio';
  String _preferredGender = 'any';
  final List<String> _equip = ['WiFi', 'Clim'];
  final List<String> _rules = ['Non fumeur'];
  final List<PickedImageData> _pickedImages = [];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _cityCtrl.dispose();
    _priceCtrl.dispose();
    _distanceCtrl.dispose();
    _roomsCtrl.dispose();
    _roommatesCtrl.dispose();
    _latitudeCtrl.dispose();
    _longitudeCtrl.dispose();
    _availableFromCtrl.dispose();
    _availableToCtrl.dispose();
    _descCtrl.dispose();
    _equipCtrl.dispose();
    _ruleCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  InputDecoration _dec(String hint, IconData icon, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: Colors.grey.shade400,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: Icon(icon, color: Colors.grey.shade500),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.softBorder, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  }

  void _addChip({
    required TextEditingController ctrl,
    required List<String> list,
    required String label,
  }) {
    final value = ctrl.text.trim();
    if (value.isEmpty) return;

    if (list.any((e) => e.toLowerCase() == value.toLowerCase())) {
      _snack('$label deja ajoute');
      return;
    }

    setState(() {
      list.add(value);
      ctrl.clear();
    });
  }

  Future<void> _pickListingImages() async {
    if (_loading) return;

    final picked = await pickMultipleImages();
    if (picked.isEmpty || !mounted) return;

    setState(() {
      for (final image in picked) {
        final alreadyExists = _pickedImages.any(
          (existing) =>
              existing.fileName == image.fileName &&
              existing.bytes.length == image.bytes.length,
        );

        if (!alreadyExists && _pickedImages.length < 6) {
          _pickedImages.add(image);
        }
      }
    });

    if (_pickedImages.length >= 6) {
      _snack('Maximum 6 photos par annonce');
    }
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );

    if (picked == null || !mounted) return;
    controller.text = _formatDate(picked);
    setState(() {});
  }

  Future<void> _publish() async {
    FocusScope.of(context).unfocus();

    final ok = _formOwnerKey.currentState?.validate() ?? false;
    if (!ok) return;

    if (_equip.isEmpty) {
      _snack('Ajoute au moins 1 equipement');
      return;
    }

    final latitudeText = _latitudeCtrl.text.trim();
    final longitudeText = _longitudeCtrl.text.trim();
    final latitude = latitudeText.isEmpty ? null : double.tryParse(latitudeText);
    final longitude = longitudeText.isEmpty
        ? null
        : double.tryParse(longitudeText);

    if (latitudeText.isNotEmpty && latitude == null) {
      _snack('Latitude invalide');
      return;
    }

    if (longitudeText.isNotEmpty && longitude == null) {
      _snack('Longitude invalide');
      return;
    }

    if ((latitude == null) != (longitude == null)) {
      _snack('Latitude et longitude doivent etre remplies ensemble');
      return;
    }

    setState(() => _loading = true);
    try {
      final city = _cityCtrl.text.trim();
      final distance = _distanceCtrl.text.trim();
      final rooms = int.tryParse(_roomsCtrl.text.trim());
      final roommateCount = int.tryParse(_roommatesCtrl.text.trim());
      final locationQuery = [
        city,
        if (distance.isNotEmpty) distance,
        'Tunisie',
      ].join(', ');

      final result = await _listingRepository.createListing(
        title: _titleCtrl.text.trim(),
        city: city,
        type: _type,
        price: int.parse(_priceCtrl.text.trim()),
        description: _descCtrl.text.trim(),
        rooms: rooms,
        location: locationQuery,
        address: city,
        campusDistanceKm: double.tryParse(distance),
        latitude: latitude,
        longitude: longitude,
        roommateCount: roommateCount,
        preferredGender: _preferredGender,
        availableNow: _availableNow,
        availableFrom: _availableFromCtrl.text.trim().isEmpty
            ? null
            : _availableFromCtrl.text.trim(),
        availableTo: _availableToCtrl.text.trim().isEmpty
            ? null
            : _availableToCtrl.text.trim(),
        smokingAllowed: _smokingAllowed,
        petsAllowed: _petsAllowed,
        amenities: _equip,
        houseRules: _rules,
        images: _pickedImages,
      );

      if (!mounted) return;
      _snack('Annonce envoyee pour validation admin');
      Navigator.pop(context, result);
    } catch (error) {
      if (!mounted) return;
      _snack(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(),
            const SizedBox(height: 20),
            _buildHeader(),
            const SizedBox(height: 18),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  children: [
                    _ownerForm(),
                    const SizedBox(height: 18),
                    _buildPublishButton(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _loading
                  ? null
                  : () {
                      final navigatorScreen = NavigatorScreen.of(context);
                      Navigator.pop(context);
                      if (navigatorScreen != null) {
                        navigatorScreen.goToHome();
                      }
                    },
              child: const Center(
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: AppColors.textDark,
                  size: 20,
                ),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            'Ajouter une annonce',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Center(
              child: Icon(
                Icons.campaign_rounded,
                color: AppColors.textDark,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox({required Widget child}) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Publiez votre annonce',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
              height: 1.15,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Remplissez les informations pour publier une annonce proprietaire de logement.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textGrey,
              height: 1.6,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ownerForm() {
    return _sectionCard(
      key: const ValueKey('owner_form'),
      child: Form(
        key: _formOwnerKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Pub Proprietaire'),
            const SizedBox(height: 14),
            TextFormField(
              controller: _titleCtrl,
              decoration: _dec(
                'Titre (ex: Studio meuble - Manar)',
                Icons.home_rounded,
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Titre obligatoire';
                if (t.length < 6) return 'Titre trop court';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cityCtrl,
              decoration: _dec('Ville', Icons.location_city_rounded),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Ville obligatoire' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: _dec('Type', Icons.apartment_rounded),
              items: const [
                DropdownMenuItem(value: 'Studio', child: Text('Studio')),
                DropdownMenuItem(
                  value: 'Colocation',
                  child: Text('Colocation'),
                ),
                DropdownMenuItem(value: 'Chambre', child: Text('Chambre')),
              ],
              onChanged: (v) => setState(() => _type = v ?? 'Studio'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priceCtrl,
              keyboardType: TextInputType.number,
              decoration: _dec('Prix (DT / mois)', Icons.payments_rounded),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Prix obligatoire';
                final n = int.tryParse(t);
                if (n == null || n <= 0) return 'Prix invalide';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _distanceCtrl,
              decoration: _dec(
                'Distance du campus (optionnel)',
                Icons.route_rounded,
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _roomsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: _dec('Nombre de chambres', Icons.bed_rounded),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _roommatesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: _dec(
                      'Nombre de colocataires',
                      Icons.groups_rounded,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _preferredGender,
              decoration: _dec('Sexe prefere', Icons.wc_rounded),
              items: const [
                DropdownMenuItem(value: 'any', child: Text('Peu importe')),
                DropdownMenuItem(value: 'male', child: Text('Garcons')),
                DropdownMenuItem(value: 'female', child: Text('Filles')),
              ],
              onChanged: (value) {
                setState(() => _preferredGender = value ?? 'any');
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _latitudeCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: _dec(
                      'Latitude (optionnel)',
                      Icons.explore_rounded,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _longitudeCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: _dec(
                      'Longitude (optionnel)',
                      Icons.pin_drop_rounded,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Disponible maintenant',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              subtitle: const Text(
                'Desactive pour definir available from et available to.',
              ),
              value: _availableNow,
              onChanged: _loading
                  ? null
                  : (value) => setState(() => _availableNow = value),
              activeColor: AppColors.primary,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Fumeur accepte',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              value: _smokingAllowed,
              onChanged: _loading
                  ? null
                  : (value) => setState(() => _smokingAllowed = value),
              activeColor: AppColors.primary,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Animaux acceptes',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              value: _petsAllowed,
              onChanged: _loading
                  ? null
                  : (value) => setState(() => _petsAllowed = value),
              activeColor: AppColors.primary,
            ),
            if (!_availableNow) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _availableFromCtrl,
                      readOnly: true,
                      onTap: _loading
                          ? null
                          : () => _pickDate(_availableFromCtrl),
                      decoration: _dec(
                        'Available from',
                        Icons.event_available_rounded,
                      ),
                      validator: (v) {
                        if (!_availableNow && (v ?? '').trim().isEmpty) {
                          return 'Date debut obligatoire';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _availableToCtrl,
                      readOnly: true,
                      onTap: _loading ? null : () => _pickDate(_availableToCtrl),
                      decoration: _dec(
                        'Available to',
                        Icons.event_busy_rounded,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _descCtrl,
              maxLines: 4,
              decoration: _dec('Description', Icons.description_rounded),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Description obligatoire';
                if (t.length < 20) return 'Description trop courte';
                return null;
              },
            ),
            const SizedBox(height: 20),
            _sectionTitle('Photos du logement'),
            const SizedBox(height: 10),
            Text(
              _pickedImages.isEmpty
                  ? 'Ajoute jusqu a 6 photos du logement.'
                  : '${_pickedImages.length} photo(s) selectionnee(s)',
              style: const TextStyle(
                color: AppColors.textGrey,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _loading ? null : _pickListingImages,
                icon: const Icon(Icons.add_photo_alternate_rounded),
                label: const Text('Ajouter des photos'),
              ),
            ),
            if (_pickedImages.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _pickedImages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final image = _pickedImages[index];
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            image.bytes,
                            width: 92,
                            height: 92,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: InkWell(
                            onTap: _loading
                                ? null
                                : () => setState(
                                      () => _pickedImages.removeAt(index),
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
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
            ],
            _chipSection(
              title: 'Equipements',
              items: _equip,
              controller: _equipCtrl,
              hint: 'Ajouter equipement',
              onAdd: () =>
                  _addChip(ctrl: _equipCtrl, list: _equip, label: 'Equipement'),
              onDelete: (value) => setState(() => _equip.remove(value)),
            ),
            const SizedBox(height: 20),
            _chipSection(
              title: 'Regles',
              items: _rules,
              controller: _ruleCtrl,
              hint: 'Ajouter regle',
              onAdd: () =>
                  _addChip(ctrl: _ruleCtrl, list: _rules, label: 'Regle'),
              onDelete: (value) => setState(() => _rules.remove(value)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipSection({
    required String title,
    required List<String> items,
    required TextEditingController controller,
    required String hint,
    required VoidCallback onAdd,
    required Function(String value) onDelete,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(title),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items.map((e) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Chip(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                label: Text(
                  e,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                deleteIconColor: AppColors.primary,
                onDeleted: _loading ? null : () => onDelete(e),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: _dec(hint, Icons.add_rounded),
                onSubmitted: (_) => onAdd(),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _loading ? null : onAdd,
              child: Container(
                height: 52,
                width: 52,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPublishButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _loading ? null : _publish,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _loading ? 'Publication...' : 'Publier',
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            const Icon(
              Icons.cloud_upload_rounded,
              color: Colors.white,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({required Widget child, Key? key}) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w800,
        color: AppColors.textDark,
      ),
    );
  }
}
