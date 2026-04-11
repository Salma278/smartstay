import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/model/property.dart';
import 'package:smartstay/widgets/buttons/primary_button.dart';
import 'package:smartstay/widgets/cards/info_card.dart';
import 'package:smartstay/widgets/cards/section_card.dart';
import 'package:smartstay/widgets/inputs/app_date_field.dart';
import 'package:smartstay/widgets/inputs/app_dropdown_field.dart';
import 'package:smartstay/widgets/inputs/app_text_field.dart';


class AddListingPage extends StatefulWidget {
  final Property? property;
  const AddListingPage({super.key, this.property});

  @override
  State<AddListingPage> createState() => _AddListingPageState();
}

class _AddListingPageState extends State<AddListingPage> {
  static const Color _textDark = Color(0xFF202020);
  static const Color _textGrey = Color(0xFF7B7B7B);
  static const Color _cardBorder = Color(0xFFEAEAEA);

  int _mode = 0;
  bool _loading = false;

  final _formOwnerKey = GlobalKey<FormState>();
  final _formStudentKey = GlobalKey<FormState>();

  final _titleCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _type = "Studio";

  final List<String> _equip = ["WiFi", "Clim"];
  final List<String> _rules = ["Non fumeur"];
  final _equipCtrl = TextEditingController();
  final _ruleCtrl = TextEditingController();

  final _needCityCtrl = TextEditingController();
  final _budgetCtrl = TextEditingController();
  String _needType = "Studio";
  final _moveInCtrl = TextEditingController();
  final _needDescCtrl = TextEditingController();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _cityCtrl.dispose();
    _priceCtrl.dispose();
    _distanceCtrl.dispose();
    _descCtrl.dispose();
    _equipCtrl.dispose();
    _ruleCtrl.dispose();
    _needCityCtrl.dispose();
    _budgetCtrl.dispose();
    _moveInCtrl.dispose();
    _needDescCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    final m = ScaffoldMessenger.of(context);
    m.clearSnackBars();
    m.showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
      prefixIcon: Icon(icon, color: Colors.grey.shade500, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: _cardBorder, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    );
  }

  void _addChip({
    required TextEditingController ctrl,
    required List<String> list,
    required String label,
  }) {
    final v = ctrl.text.trim();
    if (v.isEmpty) return;

    if (list.any((e) => e.toLowerCase() == v.toLowerCase())) {
      _snack("$label déjà ajouté");
      return;
    }

    setState(() {
      list.add(v);
      ctrl.clear();
    });
  }

  Future<void> _pickMoveInDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
    );

    if (picked != null) {
      final day = picked.day.toString().padLeft(2, '0');
      final month = picked.month.toString().padLeft(2, '0');
      final year = picked.year.toString();
      _moveInCtrl.text = "$day/$month/$year";
      setState(() {});
    }
  }

  Future<void> _publish() async {
    FocusScope.of(context).unfocus();

    final ok = _mode == 0
        ? (_formOwnerKey.currentState?.validate() ?? false)
        : (_formStudentKey.currentState?.validate() ?? false);

    if (!ok) return;

    if (_mode == 0 && _equip.isEmpty) {
      _snack("Ajoute au moins 1 équipement");
      return;
    }

    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() => _loading = false);

    if (_mode == 0) {
      final result = {
        "kind": "owner_offer",
        "title": _titleCtrl.text.trim(),
        "city": _cityCtrl.text.trim(),
        "type": _type,
        "price": int.tryParse(_priceCtrl.text.trim()) ?? 0,
        "distance": _distanceCtrl.text.trim(),
        "description": _descCtrl.text.trim(),
        "equip": _equip,
        "rules": _rules,
      };
      _snack("Annonce propriétaire publiée ✅");
      Navigator.pop(context, result);
    } else {
      final result = {
        "kind": "student_request",
        "city": _needCityCtrl.text.trim(),
        "type": _needType,
        "budget": int.tryParse(_budgetCtrl.text.trim()) ?? 0,
        "moveIn": _moveInCtrl.text.trim(),
        "description": _needDescCtrl.text.trim(),
      };
      _snack("Demande publiée ✅");
      Navigator.pop(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),
            _buildTopBar(),
            const SizedBox(height: 18),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeroHeader(),
                    const SizedBox(height: 16),
                    const InfoCard(
                      icon: Icons.lightbulb_rounded,
                      title:
                          "Conseil : ajoute un titre clair, un prix précis et une bonne description pour recevoir plus de réponses.",
                    ),
                    const SizedBox(height: 16),
                    _buildModeSelector(),
                    const SizedBox(height: 16),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: _mode == 0 ? _ownerForm() : _studentForm(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomSheet: Container(
        color: AppColors.background,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        child: SafeArea(top: false, child: _buildPublishButton()),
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
              onTap: _loading ? null : () => Navigator.pop(context),
              child: const Center(
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: _textDark,
                  size: 20,
                ),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            "Ajouter une pub",
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: _textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Center(
              child: Icon(
                Icons.auto_awesome_rounded,
                color: _textDark,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary.withOpacity(0.10), Colors.white],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 62,
            width: 62,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.campaign_rounded,
              color: AppColors.primary,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Publiez votre annonce",
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    color: _textDark,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  "Choisissez votre profil et remplissez les informations pour publier rapidement.",
                  style: TextStyle(
                    fontSize: 13.5,
                    color: _textGrey,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Choisir le type de publication",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _modeTile(
                  selected: _mode == 0,
                  title: "Propriétaire",
                  subtitle: "Publier une offre",
                  icon: Icons.home_work_rounded,
                  onTap: () => setState(() => _mode = 0),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _modeTile(
                  selected: _mode == 1,
                  title: "Étudiant",
                  subtitle: "Chercher un logement",
                  icon: Icons.school_rounded,
                  onTap: () => setState(() => _mode = 1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ownerForm() {
    return SectionCard(
      key: const ValueKey("owner_form"),
      child: Form(
        key: _formOwnerKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              title: "Pub Propriétaire",
              subtitle: "Ajoutez les détails de votre logement",
              icon: Icons.apartment_rounded,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _titleCtrl,
              hint: "Titre de l’annonce",
              prefixIcon: Icons.home_rounded,
              validator: (v) {
                final t = (v ?? "").trim();
                if (t.isEmpty) return "Titre obligatoire";
                if (t.length < 6) return "Titre trop court";
                return null;
              },
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _cityCtrl,
              hint: "Ville",
              prefixIcon: Icons.location_city_rounded,
              validator: (v) =>
                  (v ?? "").trim().isEmpty ? "Ville obligatoire" : null,
            ),
            const SizedBox(height: 12),
            AppDropdownField<String>(
              value: _type,
              hint: "Type",
              prefixIcon: Icons.apartment_rounded,
              items: const [
                DropdownMenuItem(value: "Studio", child: Text("Studio")),
                DropdownMenuItem(
                  value: "Colocation",
                  child: Text("Colocation"),
                ),
                DropdownMenuItem(value: "Chambre", child: Text("Chambre")),
              ],
              onChanged: (v) => setState(() => _type = v ?? "Studio"),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _priceCtrl,
              hint: "Prix (DT / mois)",
              prefixIcon: Icons.payments_rounded,
              keyboardType: TextInputType.number,
              validator: (v) {
                final t = (v ?? "").trim();
                if (t.isEmpty) return "Prix obligatoire";
                final n = int.tryParse(t);
                if (n == null || n <= 0) return "Prix invalide";
                return null;
              },
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _distanceCtrl,
              hint: "Distance (optionnel)",
              prefixIcon: Icons.route_rounded,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _descCtrl,
              hint: "Description",
              prefixIcon: Icons.description_rounded,
              maxLines: 4,
              validator: (v) {
                final t = (v ?? "").trim();
                if (t.isEmpty) return "Description obligatoire";
                if (t.length < 20) return "Description trop courte";
                return null;
              },
            ),
            const SizedBox(height: 22),
            _chipSection(
              title: "Équipements",
              items: _equip,
              controller: _equipCtrl,
              hint: "Ajouter un équipement",
              onAdd: () =>
                  _addChip(ctrl: _equipCtrl, list: _equip, label: "Équipement"),
              onDelete: (value) => setState(() => _equip.remove(value)),
            ),
            const SizedBox(height: 22),
            _chipSection(
              title: "Règles",
              items: _rules,
              controller: _ruleCtrl,
              hint: "Ajouter une règle",
              onAdd: () =>
                  _addChip(ctrl: _ruleCtrl, list: _rules, label: "Règle"),
              onDelete: (value) => setState(() => _rules.remove(value)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _studentForm() {
    return SectionCard(
      key: const ValueKey("student_form"),
      child: Form(
        key: _formStudentKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              title: "Pub Étudiant",
              subtitle: "Décrivez le logement recherché",
              icon: Icons.school_rounded,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _needCityCtrl,
              hint: "Ville souhaitée",
              prefixIcon: Icons.location_on_rounded,
              validator: (v) =>
                  (v ?? "").trim().isEmpty ? "Ville obligatoire" : null,
            ),
            const SizedBox(height: 12),
            AppDropdownField<String>(
              value: _needType,
              hint: "Type recherché",
              prefixIcon: Icons.apartment_rounded,
              items: const [
                DropdownMenuItem(value: "Studio", child: Text("Studio")),
                DropdownMenuItem(
                  value: "Colocation",
                  child: Text("Colocation"),
                ),
                DropdownMenuItem(value: "Chambre", child: Text("Chambre")),
              ],
              onChanged: (v) => setState(() => _needType = v ?? "Studio"),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _budgetCtrl,
              hint: "Budget max (DT / mois)",
              prefixIcon: Icons.payments_rounded,
              keyboardType: TextInputType.number,
              validator: (v) {
                final t = (v ?? "").trim();
                if (t.isEmpty) return "Budget obligatoire";
                final n = int.tryParse(t);
                if (n == null || n <= 0) return "Budget invalide";
                return null;
              },
            ),
            const SizedBox(height: 12),
            AppDateField(
              controller: _moveInCtrl,
              hint: "Date d’entrée (optionnel)",
              onTap: _pickMoveInDate,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _needDescCtrl,
              hint: "Décris ce que tu cherches",
              prefixIcon: Icons.description_rounded,
              maxLines: 4,
              validator: (v) {
                final t = (v ?? "").trim();
                if (t.isEmpty) return "Description obligatoire";
                if (t.length < 20) return "Description trop courte";
                return null;
              },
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
        Text(
          title,
          style: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: _textDark,
          ),
        ),
        const SizedBox(height: 10),
        if (items.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: items.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F4FF),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Chip(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
        if (items.isNotEmpty) const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: _dec(hint, Icons.add_rounded),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: _loading ? null : onAdd,
              child: Container(
                height: 54,
                width: 54,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(18),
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
    return PrimaryButton(
      text: _loading ? "Publication..." : "Publier maintenant",
      icon: _loading ? null : Icons.cloud_upload_rounded,
      isLoading: _loading,
      onPressed: _loading ? null : _publish,
    );
  }

  Widget _modeTile({
    required bool selected,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: _loading ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF5F8FF) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? AppColors.primary.withOpacity(0.28) : _cardBorder,
            width: selected ? 1.4 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? AppColors.primary.withOpacity(0.07)
                  : Colors.black.withOpacity(0.025),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 46,
              width: 46,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.primary.withOpacity(0.14)
                    : const Color(0xFFF7F8FC),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: _textDark,
                fontSize: 14.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: _textGrey,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Row(
      children: [
        Container(
          height: 44,
          width: 44,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: AppColors.primary, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: _textGrey,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _iconBox({required Widget child}) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: Colors.white,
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
}
