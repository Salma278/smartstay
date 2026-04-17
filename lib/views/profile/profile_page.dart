import 'package:flutter/material.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';
import 'package:smartstay/model/auth%202/domain/entities/auth_session.dart';
import 'package:smartstay/model/profile/data/repositories/api_account_repository.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';

import '../../core/constants/app_color.dart';
import '../../widgets/cards/menu_card.dart';
import '../../widgets/cards/profile_card.dart';
import '../../widgets/section_title.dart';
import '../../widgets/sections/setting_section.dart';
import '../navigation/navigator_screen.dart';
import '../settings/favorites_page.dart';
import '../settings/help_page.dart';
import '../settings/location_page.dart';
import '../settings/notifications_page.dart';
import '../settings/personal_info_page.dart';
import '../settings/settings_page.dart';
import 'edit_profile_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ApiAuthRepository _authRepository = ApiAuthRepository();
  final ApiAccountRepository _profileRepository = ApiAccountRepository();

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
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(context),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: SectionTitle(
                title: 'Manage your profile',
                subtitle:
                    'Update your personal information, preferences and account settings.',
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: FutureBuilder<_ProfileViewData>(
                future: _profileFuture,
                builder: (context, snapshot) => _buildBody(context, snapshot),
              ),
            ),
          ],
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
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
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
                style: const TextStyle(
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

    return RefreshIndicator(
      onRefresh: _refreshProfile,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: Column(
          children: [
            ProfileCard(
              name: profile.displayName,
              username: profile.email,
              role: session.isStudent
                  ? 'Etudiant - SmartStay User'
                  : session.isOwner
                  ? 'Proprietaire - SmartStay User'
                  : 'Utilisateur SmartStay',
              imageUrl: profile.avatarUrl,
            ),
            const SizedBox(height: 18),
            _buildMainActions(context, profile),
            const SizedBox(height: 18),
            if (profile.isStudent) ...[
              _buildStudentHighlights(profile),
              const SizedBox(height: 18),
            ] else if (profile.isOwner) ...[
              _buildOwnerHighlights(profile),
              const SizedBox(height: 18),
            ],
            SettingsSection(
              showChangePassword: false,
              onPersonalInfoTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PersonalInfoPage(
                      session: session,
                      profile: profile,
                    ),
                  ),
                );
              },
              onNotificationsTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationsPage(),
                  ),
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
            MenuCard(
              icon: Icons.favorite_border_rounded,
              title: 'Favorites',
              subtitle: 'Select your interests',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const FavoritesPage(),
                  ),
                );
              },
            ),
            if (profile.isStudent) ...[
              const SizedBox(height: 12),
              MenuCard(
                icon: Icons.location_on_outlined,
                title: 'Location',
                subtitle: 'Set your preferred search area',
                onTap: () async {
                  final updated = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const LocationPage(),
                    ),
                  );
                  if (updated == true) {
                    _refreshProfile();
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                final navigatorScreen = NavigatorScreen.of(context);
                if (navigatorScreen != null) {
                  navigatorScreen.goToHome();
                  return;
                }
                Navigator.pushReplacementNamed(context, '/NavigatorScreen');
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
            'My Profile',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                );
              },
              child: const Center(
                child: Icon(
                  Icons.settings_outlined,
                  color: AppColors.textDark,
                  size: 22,
                ),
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

  Widget _buildMainActions(BuildContext context, AccountProfile profile) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 54,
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
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.edit_rounded, color: AppColors.card, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Edit Profile',
                    style: TextStyle(
                      color: AppColors.card,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 54,
            child: OutlinedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                );
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.tune_rounded, color: AppColors.textDark, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Settings',
                    style: TextStyle(
                      color: AppColors.textDark,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentHighlights(AccountProfile profile) {
    final items = <Map<String, String>>[
      {
        'label': 'Universite',
        'value': profile.university?.trim().isNotEmpty == true
            ? profile.university!
            : 'A renseigner',
      },
      {
        'label': 'Budget',
        'value': profile.budget != null
            ? '${profile.budget} TND'
            : 'A renseigner',
      },
      {
        'label': 'Zone preferee',
        'value': profile.preferredLocation?.trim().isNotEmpty == true
            ? profile.preferredLocation!
            : 'A renseigner',
      },
      {
        'label': 'Colocation',
        'value': profile.roommatePreference?.trim().isNotEmpty == true
            ? profile.roommatePreference!
            : 'A renseigner',
      },
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Profil logement',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      item['label']!,
                      style: const TextStyle(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      item['value']!,
                      style: const TextStyle(
                        color: AppColors.textDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOwnerHighlights(AccountProfile profile) {
    final items = <Map<String, String>>[
      {
        'label': 'Agence',
        'value': profile.agencyName?.trim().isNotEmpty == true
            ? profile.agencyName!
            : profile.displayName,
      },
      {
        'label': 'Telephone',
        'value': profile.phone?.trim().isNotEmpty == true
            ? profile.phone!
            : 'A renseigner',
      },
      {
        'label': 'Adresse',
        'value': profile.address?.trim().isNotEmpty == true
            ? profile.address!
            : 'A renseigner',
      },
      {
        'label': 'Verification',
        'value': profile.verified ? 'Compte verifie' : 'Verification en attente',
      },
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Profil proprietaire',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      item['label']!,
                      style: const TextStyle(
                        color: AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      item['value']!,
                      style: const TextStyle(
                        color: AppColors.textDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (profile.bio?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 6),
            const Text(
              'Description',
              style: TextStyle(
                color: AppColors.textGrey,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              profile.bio!,
              style: const TextStyle(
                color: AppColors.textDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileViewData {
  const _ProfileViewData({
    required this.session,
    required this.profile,
  });

  final AuthSession session;
  final AccountProfile profile;
}
