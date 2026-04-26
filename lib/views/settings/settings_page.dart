import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';

import '../../core/constants/app_color.dart';
import '../../widgets/cards/menu_card.dart';
import '../../widgets/section_title.dart';
import 'change_password_page.dart';
import 'country_page.dart';
import 'help_page.dart';
import 'language_page.dart';
import 'notifications_page.dart';
import 'personal_info_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final authRepository = InjectionContainer.I.authRepository;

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
                title: 'Manage settings',
                subtitle:
                    'Update your account preferences, privacy and notifications.',
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const AppSpacingInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  children: [
                    MenuCard(
                      icon: Icons.person_outline_rounded,
                      title: 'Personal Information',
                      subtitle: 'View your personal account details',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PersonalInfoPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    MenuCard(
                      icon: Icons.lock_outline_rounded,
                      title: 'Change Password',
                      subtitle: 'Update your account password',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ChangePasswordPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    MenuCard(
                      icon: Icons.notifications_none_rounded,
                      title: 'Notifications',
                      subtitle: 'Manage alerts and messages',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NotificationsPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    MenuCard(
                      icon: Icons.language_rounded,
                      title: 'Language',
                      subtitle: 'Choose your application language',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LanguagePage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    MenuCard(
                      icon: Icons.flag_outlined,
                      title: 'Country',
                      subtitle: 'Choose your country',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CountryPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    MenuCard(
                      icon: Icons.help_outline_rounded,
                      title: 'Help & Support',
                      subtitle: 'Get help and contact our support team',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const HelpPage()),
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: 180,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await AuthFlow.logoutAndRedirectToLogin(
                            context,
                            authRepository: authRepository,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.card,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.circular(26),
                          ),
                        ),
                        icon: const Icon(
                          Icons.logout,
                          color: AppColors.primary,
                        ),
                        label: const Text(
                          'Logout',
                          style: AppTextStyles.style(
                            color: AppColors.textDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
                  Icons.arrow_back_ios_new,
                  color: AppColors.textDark,
                  size: 20,
                ),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            'Settings',
            style: AppTextStyles.style(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Icon(
              Icons.settings_outlined,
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
      child: child,
    );
  }
}


