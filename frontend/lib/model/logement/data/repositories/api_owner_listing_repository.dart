import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';
import 'package:smartstay/model/logement/domain/repositories/owner_listing_repository.dart';

class ApiOwnerListingRepository implements OwnerListingRepository {
  ApiOwnerListingRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<http.Response> _getWithFallback({
    required List<String> paths,
    required Map<String, String> headers,
    Map<String, String>? queryParameters,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final uri = Uri.parse(
        AppSetting.apiUrl(path),
      ).replace(queryParameters: queryParameters);
      final response = await http.get(uri, headers: headers);
      lastResponse = response;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (response.statusCode != 404) {
        return response;
      }
    }
    return lastResponse!;
  }

  Future<http.Response> _postWithFallback({
    required List<String> paths,
    required Map<String, String> headers,
    required String body,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final response = await http.post(
        Uri.parse(AppSetting.apiUrl(path)),
        headers: headers,
        body: body,
      );
      lastResponse = response;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (response.statusCode != 404) {
        return response;
      }
    }
    return lastResponse!;
  }

  Future<http.Response> _putWithFallback({
    required List<String> paths,
    required Map<String, String> headers,
    required String body,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final response = await http.put(
        Uri.parse(AppSetting.apiUrl(path)),
        headers: headers,
        body: body,
      );
      lastResponse = response;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (response.statusCode != 404) {
        return response;
      }
    }
    return lastResponse!;
  }

  Future<http.Response> _deleteWithFallback({
    required List<String> paths,
    required Map<String, String> headers,
  }) async {
    http.Response? lastResponse;
    for (final path in paths) {
      final response = await http.delete(
        Uri.parse(AppSetting.apiUrl(path)),
        headers: headers,
      );
      lastResponse = response;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response;
      }
      if (response.statusCode != 404) {
        return response;
      }
    }
    return lastResponse!;
  }

  @override
  Future<Map<String, dynamic>> createListing({
    required String title,
    required String city,
    String? wilaya,
    required String type,
    required int price,
    required String description,
    int? rooms,
    String? location,
    String? address,
    String? durationPreference,
    String? availableFrom,
    String? availableTo,
    double? campusDistanceKm,
    double? latitude,
    double? longitude,
    int? roommateCount,
    String preferredGender = 'any',
    bool availableNow = true,
    bool smokingAllowed = false,
    bool petsAllowed = false,
    List<String> amenities = const [],
    List<String> houseRules = const [],
    List<PickedImageData> images = const [],
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    if (!session.isOwner && !session.isAdmin) {
      throw Exception('Acces refuse: owner ou admin requis');
    }

    final requestBody = jsonEncode({
      'title': title.trim(),
      'city': city.trim(),
      'wilaya': wilaya?.trim(),
      'location': (location?.trim().isNotEmpty ?? false)
          ? location!.trim()
          : city.trim(),
      'price': price,
      'rooms': rooms,
      'description': description.trim(),
      'details': _mapType(type),
      'address': address?.trim(),
      'durationPreference': durationPreference?.trim(),
      'availableFrom': availableFrom?.trim(),
      'availableTo': availableTo?.trim(),
      'campusDistanceKm': campusDistanceKm,
      'latitude': latitude,
      'longitude': longitude,
      'roommateCount': roommateCount,
      'preferredGender': preferredGender,
      'availableNow': availableNow,
      'smokingAllowed': smokingAllowed,
      'petsAllowed': petsAllowed,
      'amenities': amenities,
      'houseRules': houseRules,
      'imagesBase64': images
          .map(
            (image) => {
              'fileName': image.fileName,
              'mimeType': image.mimeType ?? 'image/png',
              'imageBase64': base64Encode(image.bytes),
            },
          )
          .toList(),
    });

    final paths = session.isAdmin
        ? const ['/admin/logements', '/logements']
        : const ['/logements'];

    final response = await _postWithFallback(
      paths: paths,
      headers: {
        ...ApiAuthInterceptor.withAuthorization(
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          token: session.token,
        ),
      },
      body: requestBody,
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body['data'] as Map<String, dynamic>? ?? const {};
  }

  @override
  Future<List<Map<String, dynamic>>> fetchMyListings() async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    if (!session.isOwner) {
      throw Exception('Acces refuse: owner requis');
    }

    final response = await _getWithFallback(
      paths: const ['/logements/my-logements'],
      headers: {
        ...ApiAuthInterceptor.withAuthorization(
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          token: session.token,
        ),
      },
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  @override
  Future<Map<String, dynamic>> updateListing({
    required int logementId,
    required Map<String, dynamic> data,
    List<PickedImageData> selectedImages = const [],
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    if (!session.isOwner) {
      throw Exception('Acces refuse: owner requis');
    }

    final payload = <String, dynamic>{...data};
    if (selectedImages.isNotEmpty) {
      payload['imagesBase64'] = selectedImages
          .map(
            (image) => {
              'fileName': image.fileName,
              'mimeType': image.mimeType ?? 'image/png',
              'imageBase64': base64Encode(image.bytes),
            },
          )
          .toList();
    }

    final response = await _putWithFallback(
      paths: [
        '/logements/$logementId/request-update',
        '/logements/$logementId',
      ],
      headers: {
        ...ApiAuthInterceptor.withAuthorization(
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          token: session.token,
        ),
      },
      body: jsonEncode(payload),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body['data'] as Map<String, dynamic>? ?? const {};
  }

  @override
  Future<Map<String, dynamic>> requestDeleteListing({
    required int logementId,
    required String reason,
    String? customReason,
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    if (!session.isOwner) {
      throw Exception('Acces refuse: owner requis');
    }

    final response = await _postWithFallback(
      paths: ['/logements/$logementId/request-delete'],
      headers: {
        ...ApiAuthInterceptor.withAuthorization(
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          token: session.token,
        ),
      },
      body: jsonEncode({
        'reason': reason.trim(),
        'customReason': customReason?.trim(),
      }),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body['data'] as Map<String, dynamic>? ?? const {};
  }

  @override
  Future<Map<String, dynamic>> addListingImages({
    required int logementId,
    required List<PickedImageData> images,
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    if (!session.isOwner) {
      throw Exception('Acces refuse: owner requis');
    }
    if (images.isEmpty) {
      throw Exception('Aucune image a ajouter');
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse(AppSetting.apiUrl('/logements/$logementId/images')),
    );
    request.headers['Accept'] = 'application/json';
    request.headers.addAll(
      ApiAuthInterceptor.withAuthorization(
        headers: const {},
        token: session.token,
      ),
    );
    for (final image in images) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'images',
          image.bytes,
          filename: image.fileName,
        ),
      );
    }

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body['data'] as Map<String, dynamic>? ?? const {};
  }

  @override
  Future<Map<String, dynamic>> replaceListingImage({
    required int logementId,
    required int imageId,
    required PickedImageData image,
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    if (!session.isOwner) {
      throw Exception('Acces refuse: owner requis');
    }

    final request = http.MultipartRequest(
      'PUT',
      Uri.parse(AppSetting.apiUrl('/logements/$logementId/images/$imageId')),
    );
    request.headers['Accept'] = 'application/json';
    request.headers.addAll(
      ApiAuthInterceptor.withAuthorization(
        headers: const {},
        token: session.token,
      ),
    );
    request.files.add(
      http.MultipartFile.fromBytes(
        'image',
        image.bytes,
        filename: image.fileName,
      ),
    );

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body['data'] as Map<String, dynamic>? ?? const {};
  }

  @override
  Future<Map<String, dynamic>> deleteListingImage({
    required int logementId,
    required int imageId,
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    if (!session.isOwner) {
      throw Exception('Acces refuse: owner requis');
    }

    final response = await _deleteWithFallback(
      paths: ['/logements/$logementId/images/$imageId'],
      headers: {
        ...ApiAuthInterceptor.withAuthorization(
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          token: session.token,
        ),
      },
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    return body['data'] as Map<String, dynamic>? ?? const {};
  }

  String _mapType(String type) {
    switch (type.trim().toLowerCase()) {
      case 'studio':
        return 'studio';
      case 'colocation':
        return 'colocation';
      case 'appartement':
      case 'chambre':
      default:
        return 'appartement';
    }
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) {
      return const {};
    }

    final decoded = jsonDecode(response.body);
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  void _ensureSuccess(http.Response response, Map<String, dynamic> body) {
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/add-listing',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    final message =
        body['error']?.toString() ??
        body['message']?.toString() ??
        'Erreur serveur (${response.statusCode})';
    throw Exception(message);
  }
}
