import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_image_attachment.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';

class PublishColocationPage extends StatefulWidget {
  const PublishColocationPage({super.key, this.existingPost});

  final ColocationPost? existingPost;

  @override
  State<PublishColocationPage> createState() => _PublishColocationPageState();
}

class _PublishColocationPageState extends State<PublishColocationPage> {
  final _formKey = GlobalKey<FormState>();
  final _budgetController = TextEditingController();
  final _descriptionController = TextEditingController();

  final _publishPostUseCase =
      InjectionContainer.I.colocation.publishColocationPostUseCase;
  final _updatePostUseCase =
      InjectionContainer.I.colocation.updateColocationPostUseCase;

  String? _selectedType;
  String? _selectedWilaya;
  String? _selectedCity;
  String _selectedGender = 'mixed';
  String _selectedLifestyle = 'calme';
  bool _smoker = false;
  bool _isSubmitting = false;
  bool _isSubmitPressed = false;
  final List<PickedImageData> _pickedImages = [];

  bool get _isEditMode => widget.existingPost != null;

  static const _maxDescriptionLength = 500;
  static const double _sectionSpacing = 20;
  static const Map<String, List<String>> _tunisiaCities = {
    'Ariana': ['Ariana Ville', 'Raoued', 'Sidi Thabet', 'Soukra', 'Mnihla'],
    'Beja': ['Beja', 'Testour', 'Medjez El Bab', 'Nefza', 'Teboursouk'],
    'Ben Arous': ['Ben Arous', 'Hammam Lif', 'Mourouj', 'Rades', 'Ezzahra'],
    'Bizerte': [
      'Bizerte',
      'Menzel Bourguiba',
      'Mateur',
      'Ras Jebel',
      'Sejnane',
    ],
    'Gabes': ['Gabes', 'Mareth', 'Metouia', 'El Hamma', 'Ghannouche'],
    'Gafsa': ['Gafsa', 'Metlaoui', 'Redeyef', 'Mdhilla', 'El Ksar'],
    'Jendouba': ['Jendouba', 'Tabarka', 'Ain Draham', 'Fernana', 'Bou Salem'],
    'Kairouan': ['Kairouan', 'Haffouz', 'Sbikha', 'Oueslatia', 'Chebika'],
    'Kasserine': ['Kasserine', 'Sbeitla', 'Ferianna', 'Thala', 'Ezzouhour'],
    'Kebili': ['Kebili', 'Douz', 'Souk Lahad', 'El Faouar'],
    'Kef': ['Le Kef', 'Dahmani', 'Jerissa', 'Sakiet Sidi Youssef', 'Touiref'],
    'Mahdia': ['Mahdia', 'El Jem', 'Ksour Essef', 'Chebba', 'Ouled Chamekh'],
    'Manouba': ['Manouba', 'Douar Hicher', 'Den Den', 'Oued Ellil', 'Tebourba'],
    'Medenine': [
      'Medenine',
      'Djerba Houmt Souk',
      'Zarzis',
      'Ben Guerdane',
      'Djerba Midoun',
    ],
    'Monastir': ['Monastir', 'Beni Hassen', 'Jammel', 'Ksar Hellal', 'Moknine'],
    'Nabeul': ['Nabeul', 'Hammamet', 'Kelibia', 'Korba', 'Menzel Temime'],
    'Sfax': ['Sfax Ville', 'Sakiet Ezzit', 'Sakiet Eddaier', 'Thyna', 'Mahrès'],
    'Sidi Bouzid': ['Sidi Bouzid', 'Regueb', 'Meknassy', 'Jilma', 'Cebbala'],
    'Siliana': ['Siliana', 'Makthar', 'Bou Arada', 'Gaafour', 'Le Krib'],
    'Sousse': ['Sousse Ville', 'Akouda', 'Hammam Sousse', 'Msaken', 'Enfidha'],
    'Tataouine': ['Tataouine', 'Ghomrassen', 'Remada', 'Bir Lahmar'],
    'Tozeur': ['Tozeur', 'Nefta', 'Degache', 'Hazoua'],
    'Tunis': [
      'Bab Souika',
      'El Menzah',
      'Lac 1',
      'Lac 2',
      'La Marsa',
      'Carthage',
    ],
    'Zaghouan': ['Zaghouan', 'El Fahs', 'Nadhour', 'Bir Mcherga', 'Zriba'],
  };

  @override
  void initState() {
    super.initState();
    _prefillExistingPost();
    _descriptionController.addListener(() => setState(() {}));
  }

  void _prefillExistingPost() {
    final post = widget.existingPost;
    if (post == null) return;
    final savedWilaya = post.wilaya.trim();
    final resolvedWilaya =
        savedWilaya.isNotEmpty && _tunisiaCities.containsKey(savedWilaya)
        ? savedWilaya
        : _resolveWilayaForCity(post.city);
    final savedCity = post.city.trim();
    final hasDecimals = post.budget.truncateToDouble() != post.budget;
    _selectedWilaya = resolvedWilaya;
    _selectedCity =
        resolvedWilaya != null &&
            (_tunisiaCities[resolvedWilaya] ?? const []).contains(savedCity)
        ? savedCity
        : null;
    _budgetController.text = post.budget.toStringAsFixed(hasDecimals ? 1 : 0);
    _selectedType = post.logementType.trim().isNotEmpty
        ? post.logementType.trim()
        : null;
    _descriptionController.text = post.description;
    _selectedGender = post.gender.trim().isNotEmpty ? post.gender : 'mixed';
    _selectedLifestyle = post.lifestyle.trim().isNotEmpty
        ? post.lifestyle
        : 'calme';
    _smoker = post.smoker;
  }

  String? _resolveWilayaForCity(String city) {
    final normalized = city.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final entry in _tunisiaCities.entries) {
      final found = entry.value.any(
        (item) => item.trim().toLowerCase() == normalized,
      );
      if (found) return entry.key;
    }
    return null;
  }

  @override
  void dispose() {
    _budgetController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  InputDecoration _decoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const AppTextStyles.style(
        color: AppColors.hint,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: Icon(icon, color: AppColors.hexFF64748B, size: 20),
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const AppSpacingInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.error, width: 1.6),
      ),
    );
  }

  InputDecoration _descriptionDecoration() {
    return _decoration(
      hint:
          'Parle un peu de toi, de ton logement et de ce que tu recherches chez ton/ta futur(e) colocataire...',
      icon: Icons.edit_outlined,
    ).copyWith(
      contentPadding: const AppSpacingInsets.fromLTRB(16, 16, 16, 16),
      fillColor: AppColors.hexFFF8FAFF,
      counterText:
          '${_descriptionController.text.length}/$_maxDescriptionLength',
    );
  }

  Future<void> _pickImages() async {
    if (_isSubmitting) return;
    final picked = await pickMultipleImages();
    if (!mounted || picked.isEmpty) return;
    setState(() {
      for (final image in picked) {
        if (_pickedImages.length >= 8) break;
        final exists = _pickedImages.any(
          (item) =>
              item.fileName == image.fileName &&
              item.bytes.length == image.bytes.length,
        );
        if (!exists) {
          _pickedImages.add(image);
        }
      }
    });
  }

  void _removeImageAt(int index) {
    if (index < 0 || index >= _pickedImages.length) return;
    setState(() => _pickedImages.removeAt(index));
  }

  List<ColocationImageAttachment> _pickedImageAttachments() {
    return _pickedImages
        .map(
          (item) => ColocationImageAttachment(
            bytes: item.bytes,
            fileName: item.fileName,
            mimeType: item.mimeType,
          ),
        )
        .toList();
  }

  Future<void> _submit() async {
    final allowed = await AuthFlow.ensureAuthenticated(
      context,
      requestedRoute: '/colocation',
    );
    if (!allowed || !mounted) return;

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    try {
      if (_isEditMode) {
        await _updatePostUseCase(
          widget.existingPost!.id,
          wilaya: _selectedWilaya?.trim(),
          images: _pickedImages.isEmpty ? null : _pickedImageAttachments(),
          city: (_selectedCity ?? '').trim(),
          budget: _budgetController.text.trim(),
          logementType: _selectedType!,
          description: _descriptionController.text.trim(),
          gender: _selectedGender,
          smoker: _smoker,
          lifestyle: _selectedLifestyle,
          status: widget.existingPost!.status,
        );
      } else {
        await _publishPostUseCase(
          wilaya: _selectedWilaya?.trim(),
          images: _pickedImageAttachments(),
          city: (_selectedCity ?? '').trim(),
          budget: _budgetController.text.trim(),
          logementType: _selectedType!,
          description: _descriptionController.text.trim(),
          gender: _selectedGender,
          smoker: _smoker,
          lifestyle: _selectedLifestyle,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditMode
                ? 'Modification envoyée pour validation admin'
                : 'Annonce envoyée pour validation admin',
          ),
        ),
      );
      Navigator.of(context).pop(true);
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
      final backendMessage = error
          .toString()
          .replaceFirst('Exception: ', '')
          .trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(
            backendMessage.isEmpty
                ? 'Erreur lors de la publication'
                : backendMessage,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacingInsets.fromLTRB(24, 12, 24, bottomInset + 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: AppColors.hexFF1F2937,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _isEditMode
                            ? "Modifier l'annonce"
                            : 'Publier une annonce',
                        textAlign: TextAlign.center,
                        style: const AppTextStyles.style(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.hexFF1F2937,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    _isEditMode
                        ? 'Les changements seront visibles après validation admin.'
                        : 'Décris ton logement et tes préférences pour\ntrouver le/la colocataire idéal(e).',
                    textAlign: TextAlign.center,
                    style: const AppTextStyles.style(
                      color: AppColors.textGrey,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _label('Wilaya *'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedWilaya,
                  decoration: _decoration(
                    hint: 'Choisir la wilaya',
                    icon: Icons.map_outlined,
                  ),
                  items: _tunisiaCities.keys
                      .map(
                        (wilaya) => DropdownMenuItem(
                          value: wilaya,
                          child: Text(wilaya),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedWilaya = value;
                      _selectedCity = null;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Wilaya obligatoire';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: _sectionSpacing),
                _label('Ville * (selon wilaya)'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCity,
                  decoration: _decoration(
                    hint: _selectedWilaya == null
                        ? 'Choisis d’abord la wilaya'
                        : 'Choisir la ville',
                    icon: Icons.location_on_outlined,
                  ),
                  items: (_tunisiaCities[_selectedWilaya] ?? const [])
                      .map(
                        (city) =>
                            DropdownMenuItem(value: city, child: Text(city)),
                      )
                      .toList(),
                  onChanged: _selectedWilaya == null
                      ? null
                      : (value) => setState(() => _selectedCity = value),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Ville obligatoire';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: _sectionSpacing),
                _label('Budget mensuel (TND) *'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _budgetController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: _decoration(
                    hint: 'Ex : 400',
                    icon: Icons.payments_outlined,
                  ),
                  validator: (value) {
                    final budget = int.tryParse((value ?? '').trim());
                    if (budget == null || budget <= 0) {
                      return 'Budget obligatoire';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: _sectionSpacing),
                _label('Type de logement *'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedType,
                  decoration: _decoration(
                    hint: 'Choisir le type de logement',
                    icon: Icons.home_outlined,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'studio', child: Text('Studio')),
                    DropdownMenuItem(
                      value: 'appartement',
                      child: Text('Appartement'),
                    ),
                    DropdownMenuItem(value: 'chambre', child: Text('Chambre')),
                    DropdownMenuItem(
                      value: 'colocation',
                      child: Text('Colocation'),
                    ),
                  ],
                  onChanged: (value) => setState(() => _selectedType = value),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Type de logement obligatoire';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: _sectionSpacing),
                const Text(
                  'Préférences colocataire',
                  style: AppTextStyles.style(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.hexFF1F2937,
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 12),
                _label('Sexe'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _GenderOption(
                        icon: Icons.male_outlined,
                        label: 'Homme',
                        selected: _selectedGender == 'male',
                        onTap: () => setState(() => _selectedGender = 'male'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _GenderOption(
                        icon: Icons.female_outlined,
                        label: 'Femme',
                        selected: _selectedGender == 'female',
                        onTap: () => setState(() => _selectedGender = 'female'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _GenderOption(
                        icon: Icons.groups_outlined,
                        label: 'Mixte',
                        selected: _selectedGender == 'mixed',
                        onTap: () => setState(() => _selectedGender = 'mixed'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: _sectionSpacing),
                _label('Style de vie'),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedLifestyle,
                  decoration: _decoration(
                    hint: 'Choisir le style de vie',
                    icon: Icons.sentiment_satisfied_alt_outlined,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'calme', child: Text('Calme')),
                    DropdownMenuItem(
                      value: 'sociable',
                      child: Text('Sociable'),
                    ),
                    DropdownMenuItem(value: 'fetard', child: Text('Fêtard')),
                  ],
                  onChanged: (value) =>
                      setState(() => _selectedLifestyle = value ?? 'calme'),
                ),
                const SizedBox(height: _sectionSpacing),
                Row(
                  children: [
                    const Icon(
                      Icons.smoking_rooms_outlined,
                      size: 18,
                      color: AppColors.hexFF64748B,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Fumeur',
                        style: AppTextStyles.style(
                          fontWeight: FontWeight.w600,
                          color: AppColors.hexFF1F2937,
                        ),
                      ),
                    ),
                    Switch.adaptive(
                      value: _smoker,
                      onChanged: (value) => setState(() => _smoker = value),
                    ),
                  ],
                ),
                const SizedBox(height: _sectionSpacing),
                _label('Description *'),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _descriptionController,
                  minLines: 5,
                  maxLines: 5,
                  maxLength: _maxDescriptionLength,
                  style: const AppTextStyles.style(
                    fontSize: 14.5,
                    height: 1.45,
                    color: AppColors.hexFF1F2937,
                  ),
                  decoration: _descriptionDecoration(),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    if (text.isEmpty) {
                      return 'Description obligatoire';
                    }
                    if (text.length > _maxDescriptionLength) {
                      return 'Maximum $_maxDescriptionLength caractères';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: _sectionSpacing),
                Row(
                  children: [
                    Expanded(
                      child: _label(
                        _isEditMode
                            ? 'Nouvelles photos (optionnel)'
                            : 'Photos logement (optionnel)',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _pickImages,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: const Text('Ajouter'),
                    ),
                  ],
                ),
                if (_pickedImages.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 94,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _pickedImages.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final image = _pickedImages[index];
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: AppRadius.circular(12),
                              child: Image.memory(
                                image.bytes,
                                width: 94,
                                height: 94,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              right: 4,
                              top: 4,
                              child: Material(
                                color: AppColors.black54,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => _removeImageAt(index),
                                  child: const Padding(
                                    padding: AppSpacingInsets.all(4),
                                    child: Icon(
                                      Icons.close,
                                      size: 14,
                                      color: AppColors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: _sectionSpacing),
                Container(
                  width: double.infinity,
                  padding: const AppSpacingInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.hexFFEAF1FF,
                    borderRadius: AppRadius.circular(16),
                    border: Border.all(color: AppColors.hexFFD6E4FF),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Conseil',
                              style: AppTextStyles.style(
                                fontWeight: FontWeight.w800,
                                color: AppColors.hexFF1F2937,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Plus ta description est détaillée, plus tu as de chances de trouver le/la colocataire idéal(e) !',
                              style: AppTextStyles.style(
                                color: AppColors.hexFF475569,
                                height: 1.35,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: _sectionSpacing),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: AnimatedScale(
                    scale: _isSubmitPressed ? 0.985 : 1,
                    duration: const Duration(milliseconds: 120),
                    child: Listener(
                      onPointerDown: (_) =>
                          setState(() => _isSubmitPressed = true),
                      onPointerUp: (_) =>
                          setState(() => _isSubmitPressed = false),
                      onPointerCancel: (_) =>
                          setState(() => _isSubmitPressed = false),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.circular(16),
                          gradient: const LinearGradient(
                            colors: [
                              AppColors.hexFF1E4ED8,
                              AppColors.hexFF3B82F6,
                            ],
                          ),
                          boxShadow: [
                            AppShadows.custom(
                              color: AppColors.hex332563EB,
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _isSubmitting ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.transparent,
                            shadowColor: AppColors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadius.circular(16),
                            ),
                          ),
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: AppColors.white,
                                ),
                          label: Text(
                            _isSubmitting
                                ? (_isEditMode ? 'Envoi...' : 'Publication...')
                                : (_isEditMode
                                      ? 'Envoyer la modification'
                                      : 'Publier mon annonce'),
                            style: const AppTextStyles.style(
                              color: AppColors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Text(
      text,
      style: const AppTextStyles.style(
        fontWeight: FontWeight.w700,
        color: AppColors.hexFF1F2937,
      ),
    );
  }
}

class _GenderOption extends StatelessWidget {
  const _GenderOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const AppSpacingInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.hexFFEAF1FF : AppColors.white,
          borderRadius: AppRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.hexFF2563EB : AppColors.border,
            width: selected ? 1.7 : 1,
          ),
          boxShadow: selected
              ? [
                  AppShadows.custom(
                    color: AppColors.hex120F172A,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 19,
              color: selected ? AppColors.hexFF1E4ED8 : AppColors.hexFF64748B,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTextStyles.style(
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.primary : AppColors.hexFF334155,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
