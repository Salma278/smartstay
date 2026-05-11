import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/model/profile/data/models/grouped_universities_model.dart';
import 'package:smartstay/model/profile/data/models/university_model.dart';
import 'package:smartstay/services/profile/university_api_service.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';
import 'package:smartstay/model/profile/domain/usecases/update_my_profile_use_case.dart';
import 'package:smartstay/model/profile/domain/usecases/upload_profile_photo_use_case.dart';

import '../../core/constants/app_color.dart';
import '../../widgets/buttons/primary_button.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/inputs/app_text_field.dart';
import '../../widgets/section_title.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.profile,
    this.universityApiService,
    this.updateMyProfileUseCase,
    this.uploadProfilePhotoUseCase,
  });

  final AccountProfile profile;
  final UniversityApiService? universityApiService;
  final UpdateMyProfileUseCase? updateMyProfileUseCase;
  final UploadProfilePhotoUseCase? uploadProfilePhotoUseCase;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final TextEditingController nameController;
  late final TextEditingController usernameController;
  late final TextEditingController emailController;
  late final TextEditingController phoneController;
  late final TextEditingController addressController;
  late final TextEditingController universityController;
  late final TextEditingController budgetController;
  late final TextEditingController preferredLocationController;
  late final TextEditingController roommatePreferenceController;
  late final TextEditingController bioController;
  String _preferenceLifestyle = 'calme';
  String _preferenceGender = 'mixed';
  String _preferenceLogementType = 'colocation';
  bool _preferenceSmoker = false;
  late final UniversityApiService _universityApiService;
  GroupedUniversitiesModel? _groupedUniversities;
  List<UniversityModel> _universities = const [];
  int? _selectedUniversityId;
  double? _universityLatitude;
  double? _universityLongitude;
  late final UpdateMyProfileUseCase _updateMyProfileUseCase;
  late final UploadProfilePhotoUseCase _uploadProfilePhotoUseCase;
  bool _isUniversitiesLoading = false;
  String? _universitiesError;

  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  String? _currentAvatarUrl;
  Uint8List? _localAvatarPreviewBytes;
  bool get _isStudentProfile => widget.profile.isStudent;

  @override
  void initState() {
    super.initState();
    _universityApiService = widget.universityApiService ?? UniversityApiService();
    _updateMyProfileUseCase =
        widget.updateMyProfileUseCase ?? InjectionContainer.I.profile.updateMyProfileUseCase;
    _uploadProfilePhotoUseCase =
        widget.uploadProfilePhotoUseCase ?? InjectionContainer.I.profile.uploadProfilePhotoUseCase;
    nameController = TextEditingController(text: widget.profile.displayName);
    usernameController = TextEditingController(
      text: widget.profile.username ?? '',
    );
    emailController = TextEditingController(text: widget.profile.email);
    phoneController = TextEditingController(text: widget.profile.phone ?? '');
    addressController = TextEditingController(
      text: widget.profile.address ?? '',
    );
    universityController = TextEditingController(
      text:
          widget.profile.universityName ?? widget.profile.university ?? '',
    );
    _universityLatitude = widget.profile.universityLatitude;
    _universityLongitude = widget.profile.universityLongitude;
    budgetController = TextEditingController(
      text: widget.profile.budget?.toString() ?? '',
    );
    preferredLocationController = TextEditingController(
      text: widget.profile.preferredLocation ?? '',
    );
    roommatePreferenceController = TextEditingController(
      text: widget.profile.roommatePreference ?? '',
    );
    bioController = TextEditingController(text: widget.profile.bio ?? '');
    _preferenceLifestyle = widget.profile.preferenceLifestyle ?? 'calme';
    _preferenceGender = widget.profile.preferenceGender ?? 'mixed';
    _preferenceLogementType =
        widget.profile.preferenceLogementType ?? 'colocation';
    _preferenceSmoker = widget.profile.preferenceSmoker ?? false;
    _selectedUniversityId = widget.profile.universityId;
    _currentAvatarUrl = widget.profile.avatarUrl;
    if (_isStudentProfile) {
      _loadUniversities();
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    usernameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    addressController.dispose();
    universityController.dispose();
    budgetController.dispose();
    preferredLocationController.dispose();
    roommatePreferenceController.dispose();
    bioController.dispose();
    super.dispose();
  }

  Future<void> _loadUniversities() async {
    setState(() {
      _isUniversitiesLoading = true;
      _universitiesError = null;
    });
    try {
      final grouped = await _universityApiService.fetchGroupedUniversities();
      final list = grouped.all;
      if (!mounted) return;
      setState(() {
        _groupedUniversities = grouped;
        _universities = list;
        _isUniversitiesLoading = false;
      });
      if (_selectedUniversityId != null) {
        UniversityModel? selected;
        for (final item in list) {
          if (item.id == _selectedUniversityId) {
            selected = item;
            break;
          }
        }
        if (selected != null) {
          universityController.text = selected.name;
          _universityLatitude = selected.latitude;
          _universityLongitude = selected.longitude;
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isUniversitiesLoading = false;
        _universitiesError = 'Impossible de charger les universités pour le moment.';
      });
    }
  }

  List<UniversityModel> _filteredUniversities(List<UniversityModel> source, String query) {
    final q = query.trim().toLowerCase();
    return source.where((u) {
      if (q.isEmpty) return true;
      return u.name.toLowerCase().contains(q) ||
          u.city.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  void _openUniversityPicker() {
    final searchCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final grouped = _groupedUniversities;
            final universities = grouped == null
                ? const <UniversityModel>[]
                : _filteredUniversities(grouped.universities, searchCtrl.text);
            final faculties = grouped == null
                ? const <UniversityModel>[]
                : _filteredUniversities(grouped.faculties, searchCtrl.text);
            final privateFaculties = grouped == null
                ? const <UniversityModel>[]
                : _filteredUniversities(grouped.privateFaculties, searchCtrl.text);
            return Container(
              height: MediaQuery.of(context).size.height * 0.82,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                boxShadow: [
                  AppShadows.custom(
                    color: AppColors.black.withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Padding(
                padding: const AppSpacingInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  children: [
                    Container(
                      width: 54,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: AppRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Fac / Université',
                        style: AppTextStyles.style(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setModalState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Rechercher une fac ou une université...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _isUniversitiesLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _universitiesError != null
                          ? Center(
                              child: Text(
                                _universitiesError!,
                                textAlign: TextAlign.center,
                                style: const AppTextStyles.style(
                                  color: AppColors.textGrey,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          : (grouped == null || grouped.isEmpty)
                          ? const Center(
                              child: Text(
                                'Aucun établissement trouvé.',
                                style: AppTextStyles.style(
                                  color: AppColors.textGrey,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          : ListView(
                              children: [
                                _buildUniversitySection(
                                  title: 'Universités',
                                  icon: Icons.school_rounded,
                                  items: universities,
                                ),
                                _buildUniversitySection(
                                  title: 'Facultés',
                                  icon: Icons.account_balance_rounded,
                                  items: faculties,
                                ),
                                _buildUniversitySection(
                                  title: 'Facultés privées',
                                  icon: Icons.apartment_rounded,
                                  items: privateFaculties,
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildUniversitySection({
    required String title,
    required IconData icon,
    required List<UniversityModel> items,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const AppSpacingInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const AppSpacingInsets.only(bottom: 8),
            child: Text(
              title,
              style: const AppTextStyles.style(
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
          ),
          ...items.map((u) {
            final selected = _selectedUniversityId == u.id;
            return Padding(
              padding: const AppSpacingInsets.only(bottom: 8),
              child: Material(
                color: selected
                    ? AppColors.primary.withValues(alpha: 0.08)
                    : AppColors.surface,
                borderRadius: AppRadius.circular(14),
                child: InkWell(
                  borderRadius: AppRadius.circular(14),
                  onTap: () {
                    setState(() {
                      _selectedUniversityId = u.id;
                      universityController.text = u.name;
                      _universityLatitude = u.latitude;
                      _universityLongitude = u.longitude;
                    });
                    Navigator.pop(context);
                  },
                  child: Padding(
                    padding: const AppSpacingInsets.all(12),
                    child: Row(
                      children: [
                        Icon(icon, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                u.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const AppTextStyles.style(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                u.city,
                                style: const AppTextStyles.style(
                                  color: AppColors.textGrey,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primary,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildUniversitySelector() {
    final subtitle = universityController.text.trim().isNotEmpty
        ? universityController.text.trim()
        : 'Choisir ta fac ou université';
    return Padding(
      padding: const AppSpacingInsets.only(bottom: 12),
      child: InkWell(
        onTap: _openUniversityPicker,
        borderRadius: AppRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const AppSpacingInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.school_rounded, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Fac / Université',
                      style: AppTextStyles.style(
                        color: AppColors.textGrey,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyles.style(
                        color: AppColors.textDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.textGrey,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(
    String hint,
    IconData icon,
    TextEditingController controller, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const AppSpacingInsets.only(bottom: 12),
      child: AppTextField(
        controller: controller,
        hint: hint,
        prefixIcon: icon,
        maxLines: maxLines,
      ),
    );
  }

  Future<void> _changePhoto() async {
    if (_isUploadingPhoto) {
      return;
    }

    setState(() => _isUploadingPhoto = true);

    try {
      final pickedImage = await pickProfileImage();
      if (pickedImage == null) {
        return;
      }
      if (!mounted) return;
      setState(() {
        _localAvatarPreviewBytes = pickedImage.bytes;
      });

      final updated = await _uploadProfilePhotoUseCase(
        bytes: pickedImage.bytes,
        fileName: pickedImage.fileName,
        mimeType: pickedImage.mimeType,
      );

      if (!mounted) return;
      setState(() {
        _currentAvatarUrl = updated.avatarUrl?.trim();
      });
      _showMessage('Photo de profil mise a jour avec succes');
    } catch (error) {
      if (!mounted) return;
      if (AuthFlow.isSessionExpiredError(error)) {
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      _showMessage(
        'Echec upload photo: ${error.toString().replaceFirst('Exception: ', '')}',
      );
    } finally {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
      }
    }
  }

  Future<void> _saveChanges() async {
    FocusScope.of(context).unfocus();

    if (nameController.text.trim().isEmpty) {
      _showMessage('Le nom est obligatoire');
      return;
    }

    final email = emailController.text.trim();
    if (email.isEmpty) {
      _showMessage('L\'email est obligatoire');
      return;
    }

    if (!RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(email)) {
      _showMessage('Email invalide');
      return;
    }

    final budgetText = budgetController.text.trim();
    final budget = budgetText.isEmpty ? null : num.tryParse(budgetText);
    if (budgetText.isNotEmpty && budget == null) {
      _showMessage('Budget invalide');
      return;
    }
    if (_isStudentProfile) {
      UniversityModel? selectedUniversity;
      for (final item in _universities) {
        if (item.id == _selectedUniversityId) {
          selectedUniversity = item;
          break;
        }
      }
      if (selectedUniversity != null) {
        _universityLatitude = selectedUniversity.latitude;
        _universityLongitude = selectedUniversity.longitude;
      } else if (universityController.text.trim().isNotEmpty) {
        _universityLatitude = null;
        _universityLongitude = null;
      }
    } else {
      _selectedUniversityId = null;
      _universityLatitude = null;
      _universityLongitude = null;
    }

    setState(() => _isSaving = true);

    try {
      await _updateMyProfileUseCase(
        displayName: nameController.text,
        email: email,
        username: usernameController.text,
        phone: phoneController.text,
        address: addressController.text,
        university: _isStudentProfile ? universityController.text : null,
        universityId: _isStudentProfile ? _selectedUniversityId : null,
        universityName: _isStudentProfile ? universityController.text : null,
        universityLatitude: _isStudentProfile ? _universityLatitude : null,
        universityLongitude: _isStudentProfile ? _universityLongitude : null,
        budget: budget,
        preferredLocation: preferredLocationController.text,
        roommatePreference: roommatePreferenceController.text,
        preferenceLifestyle: _preferenceLifestyle,
        preferenceGender: _preferenceGender,
        preferenceLogementType: _preferenceLogementType,
        preferenceSmoker: _preferenceSmoker,
        bio: bioController.text,
      );

      if (!mounted) return;
      _showMessage('Profil mis a jour avec succes');
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      if (AuthFlow.isSessionExpiredError(error)) {
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée. Reconnecte-toi pour continuer.',
        );
        return;
      }
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(context),
            const SizedBox(height: 20),
            Padding(
              padding: AppSpacingInsets.symmetric(horizontal: 18),
              child: SectionTitle(
                title: 'Edit your profile',
                subtitle: widget.profile.isOwner
                    ? 'Complete your owner profile with your agency details and contact information.'
                    : 'Complete your profile with the details that matter for housing and colocation.',
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  children: [
                    SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(child: _buildAvatarEditor()),
                          const SizedBox(height: 20),
                          _buildField(
                            widget.profile.isOwner ? 'Agency name' : 'Name',
                            Icons.person_rounded,
                            nameController,
                          ),
                          _buildField(
                            'Username',
                            Icons.alternate_email_rounded,
                            usernameController,
                          ),
                          _buildField(
                            'Email',
                            Icons.email_rounded,
                            emailController,
                          ),
                          _buildField(
                            'Phone',
                            Icons.phone_rounded,
                            phoneController,
                          ),
                          _buildField(
                            'Address',
                            Icons.place_rounded,
                            addressController,
                          ),
                          if (widget.profile.isStudent) ...[
                            _buildUniversitySelector(),
                            _buildField(
                              'Budget (TND)',
                              Icons.payments_rounded,
                              budgetController,
                            ),
                            _buildField(
                              'Preferred location',
                              Icons.location_city_rounded,
                              preferredLocationController,
                            ),
                            _buildField(
                              'Colocation preference',
                              Icons.people_alt_rounded,
                              roommatePreferenceController,
                              maxLines: 3,
                            ),
                            Padding(
                              padding: const AppSpacingInsets.only(bottom: 12),
                              child: DropdownButtonFormField<String>(
                                initialValue: _preferenceLifestyle,
                                decoration: const InputDecoration(
                                  labelText: 'Lifestyle',
                                  border: OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'calme',
                                    child: Text('Calme'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'sociable',
                                    child: Text('Sociable'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'fetard',
                                    child: Text('Fetard'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() => _preferenceLifestyle = value);
                                },
                              ),
                            ),
                            Padding(
                              padding: const AppSpacingInsets.only(bottom: 12),
                              child: DropdownButtonFormField<String>(
                                initialValue: _preferenceGender,
                                decoration: const InputDecoration(
                                  labelText: 'Genre prefere',
                                  border: OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'mixed',
                                    child: Text('Mixte'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'male',
                                    child: Text('Homme'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'female',
                                    child: Text('Femme'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() => _preferenceGender = value);
                                },
                              ),
                            ),
                            Padding(
                              padding: const AppSpacingInsets.only(bottom: 12),
                              child: DropdownButtonFormField<String>(
                                initialValue: _preferenceLogementType,
                                decoration: const InputDecoration(
                                  labelText: 'Type de logement prefere',
                                  border: OutlineInputBorder(),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'colocation',
                                    child: Text('Colocation'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'studio',
                                    child: Text('Studio'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'appartement',
                                    child: Text('Appartement'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'chambre',
                                    child: Text('Chambre'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() => _preferenceLogementType = value);
                                },
                              ),
                            ),
                            SwitchListTile(
                              value: _preferenceSmoker,
                              onChanged: (value) {
                                setState(() => _preferenceSmoker = value);
                              },
                              title: const Text('Accepte fumeur'),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ],
                          _buildField(
                            widget.profile.isOwner
                                ? 'Agency description'
                                : 'Bio',
                            Icons.description_rounded,
                            bioController,
                            maxLines: 4,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    PrimaryButton(
                      text: _isSaving ? 'Saving...' : 'Save Changes',
                      icon: Icons.save_rounded,
                      onPressed: _isSaving ? () {} : _saveChanges,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarEditor() {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: AppRadius.circular(22),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.18),
          width: 1.4,
        ),
      ),
      child: Column(
        children: [
          const Text(
            'Photo de profil',
            style: AppTextStyles.style(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.profile.isStudent
                ? 'Ajoute une photo visible dans ton profil et dans Strapi.'
                : 'Ajoute le logo ou la photo principale de ton compte owner.',
            textAlign: TextAlign.center,
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          Stack(
            children: [
              GestureDetector(
                onTap: _isUploadingPhoto ? null : _changePhoto,
                child: Container(
                  height: 116,
                  width: 116,
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.circular(34),
                    boxShadow: [
                      AppShadows.custom(
                        color: AppColors.black.withValues(alpha: 0.08),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: AppRadius.circular(34),
                    child: _localAvatarPreviewBytes != null
                        ? Image.memory(
                            _localAvatarPreviewBytes!,
                            fit: BoxFit.cover,
                          )
                        : (_currentAvatarUrl != null &&
                              _currentAvatarUrl!.isNotEmpty)
                        ? Image.network(
                            _currentAvatarUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _buildAvatarFallback(),
                          )
                        : _buildAvatarFallback(),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  onTap: _isUploadingPhoto ? null : _changePhoto,
                  child: Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.card, width: 2),
                    ),
                    child: Icon(
                      _isUploadingPhoto
                          ? Icons.hourglass_top_rounded
                          : Icons.camera_alt_rounded,
                      color: AppColors.card,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isUploadingPhoto ? null : _changePhoto,
              icon: Icon(
                _isUploadingPhoto
                    ? Icons.sync_rounded
                    : Icons.add_a_photo_rounded,
                color: AppColors.white,
              ),
              label: Text(
                _isUploadingPhoto
                    ? 'Upload en cours...'
                    : 'Ajouter ou changer la photo',
                style: const AppTextStyles.style(
                  color: AppColors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                elevation: 0,
                padding: const AppSpacingInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const AppSpacingInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: InkWell(
              borderRadius: AppRadius.circular(16),
              onTap: () => Navigator.pop(context),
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
            'Edit Profile',
            style: AppTextStyles.style(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Center(
              child: Icon(
                Icons.edit_outlined,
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
        borderRadius: AppRadius.circular(16),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildAvatarFallback() {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.08),
      child: const Icon(
        Icons.person_rounded,
        color: AppColors.primary,
        size: 48,
      ),
    );
  }
}
