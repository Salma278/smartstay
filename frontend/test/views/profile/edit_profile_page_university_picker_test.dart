import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartstay/model/profile/data/models/grouped_universities_model.dart';
import 'package:smartstay/model/profile/data/models/university_model.dart';
import 'package:smartstay/services/profile/university_api_service.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';
import 'package:smartstay/model/profile/domain/repositories/account_repository.dart';
import 'package:smartstay/model/profile/domain/usecases/update_my_profile_use_case.dart';
import 'package:smartstay/model/profile/domain/usecases/upload_profile_photo_use_case.dart';
import 'package:smartstay/views/profile/edit_profile_page.dart';

class _FakeUniversityApiService extends UniversityApiService {
  _FakeUniversityApiService(this.grouped);

  final GroupedUniversitiesModel grouped;

  @override
  Future<GroupedUniversitiesModel> fetchGroupedUniversities() async => grouped;
}

class _FakeAccountRepository implements AccountRepository {
  int? savedUniversityId;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<AccountProfile> fetchMyProfile() async => _profile();

  @override
  Future<AccountProfile> updateMyProfile({
    required String displayName,
    required String email,
    String? username,
    String? phone,
    String? address,
    String? bio,
    String? university,
    int? universityId,
    String? universityName,
    double? universityLatitude,
    double? universityLongitude,
    String? preferredLocation,
    String? roommatePreference,
    String? preferenceLifestyle,
    String? preferenceGender,
    String? preferenceLogementType,
    bool? preferenceSmoker,
    num? budget,
  }) async {
    savedUniversityId = universityId;
    return _profile().copyWithUniversity(
      universityId: universityId,
      universityName: universityName,
      universityLatitude: universityLatitude,
      universityLongitude: universityLongitude,
    );
  }

  @override
  Future<AccountProfile> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileName,
    String? mimeType,
  }) async {
    return _profile();
  }
}

extension on AccountProfile {
  AccountProfile copyWithUniversity({
    int? universityId,
    String? universityName,
    double? universityLatitude,
    double? universityLongitude,
  }) {
    return AccountProfile(
      id: id,
      email: email,
      role: role,
      displayName: displayName,
      username: username,
      phone: phone,
      address: address,
      bio: bio,
      university: university,
      universityId: universityId,
      universityName: universityName,
      universityLatitude: universityLatitude,
      universityLongitude: universityLongitude,
      budget: budget,
      preferredLocation: preferredLocation,
      roommatePreference: roommatePreference,
      preferenceLifestyle: preferenceLifestyle,
      preferenceGender: preferenceGender,
      preferenceLogementType: preferenceLogementType,
      preferenceSmoker: preferenceSmoker,
      agencyName: agencyName,
      avatarUrl: avatarUrl,
      verified: verified,
    );
  }
}

AccountProfile _profile() => const AccountProfile(
  id: 1,
  email: 'student@test.com',
  role: 'student',
  displayName: 'Test Student',
  universityName: '',
);

void main() {
  testWidgets('picker displays grouped sections and saves selected universityId', (tester) async {
    final grouped = GroupedUniversitiesModel(
      universities: const [
        UniversityModel(
          id: 101,
          name: 'Université de Tunis',
          category: 'university',
          city: 'Tunis',
          latitude: 36.8,
          longitude: 10.1,
        ),
      ],
      faculties: const [
        UniversityModel(
          id: 202,
          name: 'Faculté des Sciences de Tunis',
          category: 'faculty',
          city: 'Tunis',
          latitude: 36.81,
          longitude: 10.12,
        ),
      ],
      privateFaculties: const [
        UniversityModel(
          id: 303,
          name: 'ESPRIT',
          category: 'private_faculty',
          city: 'Ariana',
          latitude: 36.9,
          longitude: 10.19,
        ),
      ],
    );

    final fakeRepo = _FakeAccountRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: EditProfilePage(
          profile: _profile(),
          universityApiService: _FakeUniversityApiService(grouped),
          updateMyProfileUseCase: UpdateMyProfileUseCase(fakeRepo),
          uploadProfilePhotoUseCase: UploadProfilePhotoUseCase(fakeRepo),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pickerTrigger = find.text('Choisir ta fac ou université');
    await tester.ensureVisible(pickerTrigger);
    await tester.tap(pickerTrigger);
    await tester.pumpAndSettle();

    expect(find.text('Universités'), findsOneWidget);
    expect(find.text('Facultés'), findsOneWidget);
    expect(find.text('Facultés privées'), findsOneWidget);

    await tester.tap(find.text('ESPRIT'));
    await tester.pumpAndSettle();

    final saveButton = find.text('Save Changes');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(fakeRepo.savedUniversityId, 303);
  });
}
