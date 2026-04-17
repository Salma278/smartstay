import 'package:flutter/material.dart';
import 'package:smartstay/views/navigation/navigator_screen.dart';
import 'package:smartstay/views/home/api_owner_listing_repository.dart';

import '../../core/constants/app_color.dart';

class AddListingPage extends StatefulWidget {
  const AddListingPage({super.key});

  @override
  State<AddListingPage> createState() => _AddListingPageState();
}

class _AddListingPageState extends State<AddListingPage> {
  final ApiOwnerListingRepository _listingRepository = ApiOwnerListingRepository();
  bool _loading = false;
  final _formOwnerKey = GlobalKey<FormState>();

  final _titleCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _type = 'Studio';

  final List<String> _equip = ['WiFi', 'Clim'];
  final List<String> _rules = ['Non fumeur'];
  final _equipCtrl = TextEditingController();
  final _ruleCtrl = TextEditingController();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _cityCtrl.dispose();
    _priceCtrl.dispose();
    _distanceCtrl.dispose();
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

  Future<void> _publish() async {
    FocusScope.of(context).unfocus();

    final ok = _formOwnerKey.currentState?.validate() ?? false;
    if (!ok) return;

    if (_equip.isEmpty) {
      _snack('Ajoute au moins 1 equipement');
      return;
    }

    setState(() => _loading = true);
    try {
      final city = _cityCtrl.text.trim();
      final distance = _distanceCtrl.text.trim();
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
        location: locationQuery,
        address: city,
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
            ),
            const SizedBox(height: 12),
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
