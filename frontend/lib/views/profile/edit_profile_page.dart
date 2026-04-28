import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/core/utils/image_picker_service.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';

import '../../core/constants/app_color.dart';
import '../../widgets/buttons/primary_button.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/inputs/app_text_field.dart';
import '../../widgets/section_title.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key, required this.profile});

  final AccountProfile profile;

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
  final _updateMyProfileUseCase =
      InjectionContainer.I.profile.updateMyProfileUseCase;
  final _uploadProfilePhotoUseCase =
      InjectionContainer.I.profile.uploadProfilePhotoUseCase;

  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  String? _currentAvatarUrl;

  @override
  void initState() {
    super.initState();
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
      text: widget.profile.university ?? '',
    );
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
    _currentAvatarUrl = widget.profile.avatarUrl;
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

      final updated = await _uploadProfilePhotoUseCase(
        bytes: pickedImage.bytes,
        fileName: pickedImage.fileName,
        mimeType: pickedImage.mimeType,
      );

      if (!mounted) return;
      setState(() {
        _currentAvatarUrl = updated.avatarUrl;
      });
      _showMessage('Photo de profil mise a jour');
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

    setState(() => _isSaving = true);

    try {
      await _updateMyProfileUseCase(
        displayName: nameController.text,
        email: email,
        username: usernameController.text,
        phone: phoneController.text,
        address: addressController.text,
        university: universityController.text,
        budget: budget,
        preferredLocation: preferredLocationController.text,
        roommatePreference: roommatePreferenceController.text,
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
                            _buildField(
                              'University',
                              Icons.school_rounded,
                              universityController,
                            ),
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
                          ],
                          _buildField(
                            widget.profile.isOwner
                                ? 'Agency description'
                                : 'Bio',
                            Icons.description_rounded,
                            bioController,
                            maxLines: 4,
                          ),
                          if (!kIsWeb)
                            const Padding(
                              padding: AppSpacingInsets.only(top: 6),
                              child: Text(
                                'Le changement de photo est actuellement activé sur la version web.',
                                style: AppTextStyles.style(
                                  color: AppColors.textGrey,
                                  fontSize: 12.5,
                                ),
                              ),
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
              Container(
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
                  child:
                      _currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty
                      ? Image.network(
                          _currentAvatarUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _buildAvatarFallback(),
                        )
                      : _buildAvatarFallback(),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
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
            ],
          ),
          const SizedBox(height: 14),
          if (kIsWeb)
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
          if (!kIsWeb)
            const Padding(
              padding: AppSpacingInsets.only(top: 6),
              child: Text(
                'Le changement de photo est activé sur la version web.',
                style: AppTextStyles.style(
                  color: AppColors.textGrey,
                  fontSize: 12.5,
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
