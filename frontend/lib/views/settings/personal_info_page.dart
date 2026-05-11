import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/utils/auth_flow.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';

import '../../core/constants/app_color.dart';

class PersonalInfoPage extends StatefulWidget {
  const PersonalInfoPage({super.key, this.session, this.profile});

  final AuthSession? session;
  final AccountProfile? profile;

  @override
  State<PersonalInfoPage> createState() => _PersonalInfoPageState();
}

class _PersonalInfoPageState extends State<PersonalInfoPage> {
  final _getSavedSessionUseCase =
      InjectionContainer.I.auth.getSavedSessionUseCase;
  final _fetchMyProfileUseCase =
      InjectionContainer.I.profile.fetchMyProfileUseCase;

  late Future<_PersonalInfoViewData> _viewDataFuture;

  @override
  void initState() {
    super.initState();
    _viewDataFuture = _loadData();
  }

  Future<_PersonalInfoViewData> _loadData() async {
    final session = widget.session ?? await _getSavedSessionUseCase();
    final profile = widget.profile ?? await _fetchMyProfileUseCase();

    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    return _PersonalInfoViewData(session: session, profile: profile);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Informations personnelles'),
        centerTitle: true,
        backgroundColor: AppColors.background,
        elevation: 0,
      ),
      body: FutureBuilder<_PersonalInfoViewData>(
        future: _viewDataFuture,
        builder: (context, snapshot) {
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
                child: Text(
                  snapshot.error.toString().replaceFirst('Exception: ', ''),
                  textAlign: TextAlign.center,
                  style: const AppTextStyles.style(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }

          final data = snapshot.data;
          if (data == null) {
            return const SizedBox.shrink();
          }

          return SingleChildScrollView(
            padding: const AppSpacingInsets.all(18),
            child: Column(
              children: [
                Container(
                  padding: const AppSpacingInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: AppRadius.circular(22),
                    boxShadow: [
                      AppShadows.custom(
                        color: AppColors.black.withValues(alpha: 0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 42,
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.12,
                        ),
                        backgroundImage: data.profile.avatarUrl != null
                            ? NetworkImage(data.profile.avatarUrl!)
                            : null,
                        child: data.profile.avatarUrl == null
                            ? const Icon(
                                Icons.person,
                                size: 40,
                                color: AppColors.primary,
                              )
                            : null,
                      ),
                      const SizedBox(height: 18),
                      _infoTile(
                        icon: Icons.person_outline_rounded,
                        label: 'Nom complet',
                        value: data.profile.displayName,
                      ),
                      const SizedBox(height: 12),
                      _infoTile(
                        icon: Icons.mail_outline_rounded,
                        label: 'Email',
                        value: data.profile.email,
                      ),
                      const SizedBox(height: 12),
                      _infoTile(
                        icon: Icons.phone_outlined,
                        label: 'Telephone',
                        value: data.profile.phone?.trim().isNotEmpty == true
                            ? data.profile.phone!
                            : 'Non renseigné',
                      ),
                      const SizedBox(height: 12),
                      _infoTile(
                        icon: Icons.place_outlined,
                        label: 'Adresse',
                        value: data.profile.address?.trim().isNotEmpty == true
                            ? data.profile.address!
                            : 'Non renseigné',
                      ),
                      if (data.profile.isStudent) ...[
                        const SizedBox(height: 12),
                        _infoTile(
                          icon: Icons.school_outlined,
                          label: 'Fac / Universite',
                          value: (() {
                            final universityLabel =
                                data.profile.universityProfile?.name ??
                                data.profile.universityName ??
                                data.profile.university;
                            return universityLabel?.trim().isNotEmpty == true
                                ? universityLabel!
                                : 'Non renseigné';
                          })(),
                        ),
                        const SizedBox(height: 12),
                        _infoTile(
                          icon: Icons.payments_outlined,
                          label: 'Budget',
                          value: data.profile.budget != null
                              ? '${data.profile.budget} TND'
                              : 'Non renseigné',
                        ),
                        const SizedBox(height: 12),
                        _infoTile(
                          icon: Icons.location_city_outlined,
                          label: 'Localisation preferee',
                          value:
                              data.profile.preferredLocation
                                      ?.trim()
                                      .isNotEmpty ==
                                  true
                              ? data.profile.preferredLocation!
                              : 'Non renseigné',
                        ),
                        const SizedBox(height: 12),
                        _infoTile(
                          icon: Icons.people_outline_rounded,
                          label: 'Preference colocation',
                          value:
                              data.profile.roommatePreference
                                      ?.trim()
                                      .isNotEmpty ==
                                  true
                              ? data.profile.roommatePreference!
                              : 'Non renseigné',
                        ),
                      ] else if (data.profile.isOwner) ...[
                        const SizedBox(height: 12),
                        _infoTile(
                          icon: Icons.business_outlined,
                          label: 'Agence',
                          value:
                              data.profile.agencyName?.trim().isNotEmpty == true
                              ? data.profile.agencyName!
                              : data.profile.displayName,
                        ),
                        const SizedBox(height: 12),
                        _infoTile(
                          icon: Icons.description_outlined,
                          label: 'Description',
                          value: data.profile.bio?.trim().isNotEmpty == true
                              ? data.profile.bio!
                              : 'Non renseigné',
                        ),
                      ],
                      const SizedBox(height: 12),
                      _infoTile(
                        icon: Icons.school_outlined,
                        label: 'Role',
                        value: data.profile.roleLabel,
                      ),
                      const SizedBox(height: 12),
                      _infoTile(
                        icon: Icons.verified_user_outlined,
                        label: 'Statut',
                        value: data.profile.verified ? 'Verifie' : 'En attente',
                        successDot: data.profile.verified,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    bool successDot = false,
  }) {
    return Container(
      padding: const AppSpacingInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: AppRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const AppTextStyles.style(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const AppTextStyles.style(
                    color: AppColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (successDot)
            Container(
              height: 10,
              width: 10,
              decoration: const BoxDecoration(
                color: AppColors.green,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}

class _PersonalInfoViewData {
  const _PersonalInfoViewData({required this.session, required this.profile});

  final AuthSession session;
  final AccountProfile profile;
}
