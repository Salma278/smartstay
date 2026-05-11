import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/services/profile/university_api_service.dart';

class _FakeAuthRepository extends ApiAuthRepository {
  _FakeAuthRepository(this._session);

  final AuthSession _session;

  @override
  Future<AuthSession?> getSavedSession() async => _session;
}

void main() {
  test('UniversityApiService handles success', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/universities');
      return http.Response(
        jsonEncode({
          'data': [
            {
              'id': 1,
              'name': 'ISI Kef',
              'city': 'Kef',
              'latitude': 36.1781,
              'longitude': 8.7049,
            },
          ],
        }),
        200,
      );
    });
    final service = UniversityApiService(
      client: client,
      authRepository: _FakeAuthRepository(
        const AuthSession(
          token: 'test-token',
          userId: 1,
          email: 'student@test.com',
          userRole: 'student',
        ),
      ),
    );
    final list = await service.fetchUniversities();
    expect(list.length, 1);
    expect(list.first.name, 'ISI Kef');
  });

  test('UniversityApiService handles error', () async {
    final client = MockClient((request) async {
      return http.Response(jsonEncode({'message': 'boom'}), 500);
    });
    final service = UniversityApiService(
      client: client,
      authRepository: _FakeAuthRepository(
        const AuthSession(
          token: 'test-token',
          userId: 1,
          email: 'student@test.com',
          userRole: 'student',
        ),
      ),
    );
    expect(service.fetchUniversities(), throwsException);
  });

  test('parses grouped response and calls /universities/grouped', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/universities/grouped');
      return http.Response(
        jsonEncode({
          'data': {
            'universities': [
              {
                'id': 10,
                'name': 'Université de Tunis',
                'category': 'university',
                'city': 'Tunis',
                'latitude': 36.8,
                'longitude': 10.1,
              },
            ],
            'faculties': [
              {
                'id': 20,
                'name': 'Faculté des Sciences',
                'category': 'faculty',
                'city': 'Tunis',
                'latitude': 36.81,
                'longitude': 10.12,
              },
            ],
            'privateFaculties': [
              {
                'id': 30,
                'name': 'ESPRIT',
                'category': 'private_faculty',
                'city': 'Ariana',
                'latitude': 36.9,
                'longitude': 10.19,
              },
            ],
          },
        }),
        200,
      );
    });
    final service = UniversityApiService(
      client: client,
      authRepository: _FakeAuthRepository(
        const AuthSession(
          token: 'test-token',
          userId: 1,
          email: 'student@test.com',
          userRole: 'student',
        ),
      ),
    );

    final grouped = await service.fetchGroupedUniversities();
    expect(grouped.universities.length, 1);
    expect(grouped.faculties.length, 1);
    expect(grouped.privateFaculties.length, 1);
    expect(grouped.all.length, 3);
  });
}
