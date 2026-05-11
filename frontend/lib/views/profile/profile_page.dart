import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';

import '../../core/constants/app_color.dart';
import '../../widgets/cards/menu_card.dart';
import '../../widgets/cards/profile_card.dart';
import '../../widgets/sections/setting_section.dart';
import '../navigation/navigator_screen.dart';
import '../settings/favorites_page.dart';
import '../settings/help_page.dart';
import '../settings/location_page.dart';
import '../settings/notifications_page.dart';
import '../settings/personal_info_page.dart';
import '../settings/settings_page.dart';
import 'edit_profile_page.dart';
import 'my_logements_page.dart';
import 'my_publications_page.dart';
import 'profile_details_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;
  final _fetchMyProfileUseCase =
      InjectionContainer.I.profile.fetchMyProfileUseCase;

  late Future<_ProfileViewData> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<_ProfileViewData> _loadProfile() async {
    final session = await _getSavedSessionUseCase();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    final profile = await _fetchMyProfileUseCase();
    return _ProfileViewData(session: session, profile: profile);
  }

  Future<void> _refreshProfile() async {
    setState(() {
      _profileFuture = _loadProfile();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: FutureBuilder<_ProfileViewData>(
          future: _profileFuture,
          builder: (context, snapshot) => _buildBody(context, snapshot),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncSnapshot<_ProfileViewData> snapshot,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.hasError) {
      if (AuthFlow.isSessionExpiredError(snapshot.error)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          AuthFlow.logoutAndRedirectToLogin(
            context,
            message: 'Session expirée. Reconnecte-toi pour continuer.',
          );
        });
        return const Center(child: CircularProgressIndicator());
      }

      return Center(
        child: Padding(
          padding: const AppSpacingInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.primary,
                size: 42,
              ),
              const SizedBox(height: 14),
              Text(
                snapshot.error.toString().replaceFirst('Exception: ', ''),
                textAlign: TextAlign.center,
                style: const AppTextStyles.style(
                  color: AppColors.textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: _refreshProfile,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    final data = snapshot.data;
    if (data == null) {
      return const SizedBox.shrink();
    }

    final profile = data.profile;
    final session = data.session;
    final roleLabel = session.isStudent
        ? 'Etudiant SmartStay'
        : session.isOwner
        ? 'Proprietaire SmartStay'
        : 'Utilisateur SmartStay';

    return RefreshIndicator(
      onRefresh: _refreshProfile,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const AppSpacingInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopBar(context),
            const SizedBox(height: 18),
            _buildHeader(),
            const SizedBox(height: 22),
            ProfileCard(
              name: profile.displayName,
              username: profile.email,
              role: roleLabel,
              imageUrl: profile.avatarUrl,
              verified: profile.verified,
            ),
            const SizedBox(height: 16),
            _buildMainActions(context, profile, roleLabel),
            const SizedBox(height: 22),
            _buildRightColumn(context, session, profile),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Row(
      children: [
        _iconButton(
          icon: Icons.arrow_back_ios_new_rounded,
          onTap: () {
            final navigatorScreen = NavigatorScreen.of(context);
            if (navigatorScreen != null) {
              navigatorScreen.goToHome();
              return;
            }
            Navigator.pushReplacementNamed(context, '/NavigatorScreen');
          },
        ),
        const Spacer(),
        const Text(
          'My Profile',
          style: AppTextStyles.style(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        const Spacer(),
        _iconButton(
          icon: Icons.settings_outlined,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ).then((_) => _refreshProfile());
          },
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return const Padding(
      padding: AppSpacingInsets.only(left: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Profile',
            style: AppTextStyles.style(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Gere tes informations, tes preferences et les reglages de ton compte au meme endroit.',
            style: AppTextStyles.style(
              color: AppColors.textGrey,
              fontSize: 14.5,
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconButton({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: AppColors.card,
      borderRadius: AppRadius.circular(16),
      child: InkWell(
        borderRadius: AppRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: AppRadius.circular(16),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Icon(icon, color: AppColors.textDark, size: 20),
        ),
      ),
    );
  }

  Widget _buildMainActions(
    BuildContext context,
    AccountProfile profile,
    String roleLabel,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final editButton = SizedBox(
          height: 52,
          child: ElevatedButton(
            onPressed: () async {
              final updated = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => EditProfilePage(profile: profile),
                ),
              );

              if (updated == true) {
                _refreshProfile();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.card,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.circular(16),
              ),
            ),
            child: const Text(
              'Edit Profile',
              style: AppTextStyles.style(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        );

        final detailsButton = SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfileDetailsPage(
                    profile: profile,
                    roleLabel: roleLabel,
                  ),
                ),
              );
            },
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.card,
              side: const BorderSide(color: AppColors.surfaceBorder),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.circular(16),
              ),
            ),
            icon: const Icon(
              Icons.badge_outlined,
              color: AppColors.textDark,
              size: 19,
            ),
            label: const Text(
              'Voir mes informations',
              style: AppTextStyles.style(
                color: AppColors.textDark,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        );

        final settingsButton = SizedBox(
          height: 52,
          child: OutlinedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              ).then((_) => _refreshProfile());
            },
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.card,
              side: const BorderSide(color: AppColors.surfaceBorder),
              shape: RoundedRectangleBorder(
                borderRadius: AppRadius.circular(16),
              ),
            ),
            child: const Text(
              'Settings',
              style: AppTextStyles.style(
                color: AppColors.textDark,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ),
        );

        return Column(
          children: [
            SizedBox(width: double.infinity, child: editButton),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: detailsButton),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: settingsButton),
          ],
        );
      },
    );
  }

  Widget _buildRightColumn(
    BuildContext context,
    AuthSession session,
    AccountProfile profile,
  ) {
    return Column(
      children: [
        SettingsSection(
          showChangePassword: false,
          onPersonalInfoTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    PersonalInfoPage(session: session, profile: profile),
              ),
            );
          },
          onNotificationsTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsPage()),
            );
          },
          onHelpTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HelpPage()),
            );
          },
        ),
        const SizedBox(height: 18),
        _buildSectionCard(
          title: 'Shortcuts',
          child: Column(
            children: [
              MenuCard(
                icon: Icons.favorite_border_rounded,
                title: 'Favorites',
                subtitle: 'Retrouve les logements que tu as gardes',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FavoritesPage()),
                  );
                },
              ),
              if (profile.isStudent) ...[
                const SizedBox(height: 12),
                MenuCard(
                  icon: Icons.campaign_outlined,
                  title: 'Mes publications',
                  subtitle: 'Modifier et supprimer tes annonces colocation',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyPublicationsPage(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                MenuCard(
                  icon: Icons.location_on_outlined,
                  title: 'Location',
                  subtitle: 'Ajuste ta zone de recherche',
                  onTap: () async {
                    final updated = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(builder: (_) => const LocationPage()),
                    );
                    if (updated == true) {
                      _refreshProfile();
                    }
                  },
                ),
              ] else if (profile.isOwner) ...[
                const SizedBox(height: 12),
                MenuCard(
                  icon: Icons.home_work_outlined,
                  title: 'Mes logements',
                  subtitle: 'Modifier et supprimer tes annonces',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => MyLogementsPage()),
                    );
                  },
                ),
                const SizedBox(height: 12),
                MenuCard(
                  icon: Icons.payments_rounded,
                  title: 'Paiements logements',
                  subtitle: 'Payer ou refuser les frais de publication',
                  onTap: () {
                    Navigator.pushNamed(context, '/owner-payments');
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.circular(22),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const AppTextStyles.style(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _ProfileViewData {
  const _ProfileViewData({required this.session, required this.profile});

  final AuthSession session;
  final AccountProfile profile;
}
