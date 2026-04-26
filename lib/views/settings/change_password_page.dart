import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';

import '../../core/constants/app_color.dart';
import '../../widgets/buttons/primary_button.dart';
import '../../widgets/cards/section_card.dart';
import '../../widgets/inputs/app_password_field.dart';
import '../../widgets/section_title.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final currentPasswordController = TextEditingController();
  final newPasswordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final _accountRepository = InjectionContainer.I.accountRepository;
  bool _isSaving = false;

  @override
  void dispose() {
    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _savePassword() async {
    if (currentPasswordController.text.isEmpty ||
        newPasswordController.text.isEmpty ||
        confirmPasswordController.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Remplis tous les champs')));
      return;
    }

    if (newPasswordController.text != confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Les mots de passe ne correspondent pas')),
      );
      return;
    }

    final newPassword = newPasswordController.text.trim();
    if (newPassword.length < 8 ||
        !RegExp(r'[A-Z]').hasMatch(newPassword) ||
        !RegExp(r'\d').hasMatch(newPassword)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Min 8 caracteres, 1 majuscule et 1 chiffre'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _accountRepository.changePassword(
        currentPassword: currentPasswordController.text,
        newPassword: newPassword,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe modifie avec succes')),
      );
      Navigator.pop(context);
    } catch (error) {
      if (AuthFlow.isSessionExpiredError(error)) {
        await AuthFlow.logoutAndRedirectToLogin(
          context,
          message: 'Session expirée, reconnecte-toi',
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
      if (mounted) {
        setState(() => _isSaving = false);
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
            _buildTopBar(context),
            const SizedBox(height: 20),
            const Padding(
              padding: AppSpacingInsets.symmetric(horizontal: 18),
              child: SectionTitle(
                title: 'Change your password',
                subtitle: 'Update your account password securely.',
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 24),
                child: SectionCard(
                  child: Column(
                    children: [
                      AppPasswordField(
                        controller: currentPasswordController,
                        hint: 'Current password',
                      ),
                      const SizedBox(height: 12),
                      AppPasswordField(
                        controller: newPasswordController,
                        hint: 'New password',
                      ),
                      const SizedBox(height: 12),
                      AppPasswordField(
                        controller: confirmPasswordController,
                        hint: 'Confirm password',
                      ),
                      const SizedBox(height: 20),
                      PrimaryButton(
                        text: _isSaving ? 'Saving...' : 'Save',
                        onPressed: _isSaving ? () {} : _savePassword,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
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
                  Icons.arrow_back_ios_new,
                  color: AppColors.textPrimary,
                  size: 20,
                ),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            'Change Password',
            style: AppTextStyles.style(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Icon(
              Icons.lock_outline_rounded,
              color: AppColors.textPrimary,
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
        color: AppColors.white,
        borderRadius: AppRadius.circular(16),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

