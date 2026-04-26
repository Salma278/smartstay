// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/constants/app_color.dart';

class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key});

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  String? selectedLanguage;
  final TextEditingController autreController = TextEditingController();

  @override
  void dispose() {
    autreController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const languages = ['English', 'Francais', 'Arabe', 'Italiano', 'Autre'];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(context),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  children: [
                    _sectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Choose your language',
                            style: AppTextStyles.style(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 15),
                          ...languages.map((language) {
                            return RadioListTile<String>(
                              title: Text(language),
                              value: language,
                              groupValue: selectedLanguage,
                              activeColor: AppColors.primary,
                              onChanged: (value) {
                                setState(() {
                                  selectedLanguage = value;
                                  if (selectedLanguage != 'Autre') {
                                    autreController.clear();
                                  }
                                });
                              },
                            );
                          }),
                          if (selectedLanguage == 'Autre') ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: autreController,
                              decoration: InputDecoration(
                                hintText: 'Write your language',
                                filled: true,
                                fillColor: AppColors.card,
                                border: OutlineInputBorder(
                                  borderRadius: AppRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: () {
                                final language = selectedLanguage == 'Autre'
                                    ? autreController.text
                                    : (selectedLanguage ?? '');

                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Language saved: $language'),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: AppRadius.circular(18),
                                ),
                              ),
                              child: const Text(
                                'Save',
                                style: AppTextStyles.style(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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
            'Language',
            style: AppTextStyles.style(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Icon(
              Icons.language_rounded,
              color: AppColors.textDark,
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
      child: Center(child: child),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.circular(24),
        boxShadow: [
          AppShadows.custom(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

