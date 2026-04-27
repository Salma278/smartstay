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

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _authRepository = InjectionContainer.I.authRepository;
  final _profileRepository = InjectionContainer.I.accountRepository;

  late Future<_ProfileViewData> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<_ProfileViewData> _loadProfile() async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée, reconnecte-toi');
    }

    final profile = await _profileRepository.fetchMyProfile();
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
            authRepository: _authRepository,
            message: 'Session expirée, reconnecte-toi',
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 1080;

          return SingleChildScrollView(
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
                _buildMainActions(context, profile),
                const SizedBox(height: 22),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: Column(
                          children: [
                            _buildIdentityCard(profile),
                            const SizedBox(height: 18),
                            if (profile.isStudent)
                              _buildStudentHighlights(profile)
                            else if (profile.isOwner)
                              _buildOwnerHighlights(profile),
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 5,
                        child: _buildRightColumn(context, session, profile),
                      ),
                    ],
                  )
                else ...[
                  _buildIdentityCard(profile),
                  const SizedBox(height: 18),
                  if (profile.isStudent)
                    _buildStudentHighlights(profile)
                  else if (profile.isOwner)
                    _buildOwnerHighlights(profile),
                  const SizedBox(height: 18),
                  _buildRightColumn(context, session, profile),
                ],
              ],
            ),
          );
        },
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

  Widget _buildMainActions(BuildContext context, AccountProfile profile) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 640;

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

        if (compact) {
          return Column(
            children: [
              SizedBox(width: double.infinity, child: editButton),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: settingsButton),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: editButton),
            const SizedBox(width: 12),
            Expanded(child: settingsButton),
          ],
        );
      },
    );
  }

  Widget _buildIdentityCard(AccountProfile profile) {
    final items = <MapEntry<String, String>>[
      MapEntry('Name', profile.displayName),
      MapEntry('Email', profile.email),
      MapEntry('Phone', _orFallback(profile.phone, 'A renseigner')),
      MapEntry('Address', _orFallback(profile.address, 'A renseigner')),
    ];

    return _buildSectionCard(
      title: 'Profile details',
      child: Column(
        children: [
          ...items.map((item) => _buildSimpleInfoTile(item.key, item.value)),
          if (profile.bio?.trim().isNotEmpty == true)
            _buildSimpleInfoTile('Bio', profile.bio!, multiline: true),
        ],
      ),
    );
  }

  Widget _buildStudentHighlights(AccountProfile profile) {
    final items = <MapEntry<String, String>>[
      MapEntry('University', _orFallback(profile.university, 'A renseigner')),
      MapEntry(
        'Budget',
        profile.budget != null ? '${profile.budget} TND' : 'A renseigner',
      ),
      MapEntry(
        'Preferred area',
        _orFallback(profile.preferredLocation, 'A renseigner'),
      ),
      MapEntry(
        'Roommate',
        _orFallback(profile.roommatePreference, 'A renseigner'),
      ),
    ];

    return _buildSectionCard(
      title: 'Housing preferences',
      child: Column(
        children: items
            .map((item) => _buildSimpleInfoTile(item.key, item.value))
            .toList(),
      ),
    );
  }

  Widget _buildOwnerHighlights(AccountProfile profile) {
    final items = <MapEntry<String, String>>[
      MapEntry('Agency', _orFallback(profile.agencyName, profile.displayName)),
      MapEntry('Phone', _orFallback(profile.phone, 'A renseigner')),
      MapEntry('Address', _orFallback(profile.address, 'A renseigner')),
      MapEntry(
        'Verification',
        profile.verified ? 'Compte verifie' : 'Verification en attente',
      ),
    ];

    return _buildSectionCard(
      title: 'Owner details',
      child: Column(
        children: [
          ...items.map((item) => _buildSimpleInfoTile(item.key, item.value)),
          if (profile.bio?.trim().isNotEmpty == true)
            _buildSimpleInfoTile('Description', profile.bio!, multiline: true),
        ],
      ),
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
                      MaterialPageRoute(
                        builder: (_) => const MyLogementsPage(),
                      ),
                    );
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

  Widget _buildSimpleInfoTile(
    String label,
    String value, {
    bool multiline = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const AppSpacingInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.surfaceBorder)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const AppTextStyles.style(
              color: AppColors.textGrey,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            value,
            style: AppTextStyles.style(
              color: AppColors.textDark,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              height: multiline ? 1.5 : 1.35,
            ),
          ),
        ],
      ),
    );
  }

  String _orFallback(String? value, String fallback) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return fallback;
    }
    return trimmed;
  }
}

class _ProfileViewData {
  const _ProfileViewData({required this.session, required this.profile});

  final AuthSession session;
  final AccountProfile profile;
}
