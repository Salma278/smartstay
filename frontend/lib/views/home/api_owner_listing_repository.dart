import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';

class ApiOwnerListingRepository {
  ApiOwnerListingRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<Map<String, dynamic>> createListing({
    required String title,
    required String city,
    required String type,
    required int price,
    required String description,
    String? location,
    String? address,
    String? durationPreference,
    String? availableFrom,
    String? availableTo,
    double? latitude,
    double? longitude,
    bool availableNow = true,
    bool smokingAllowed = false,
    bool petsAllowed = false,
    List<PickedImageData> images = const [],
  }) async {
    final session = await _authRepository.getSavedSession();
    if (session == null || !session.isOwner) {
      throw Exception('Session owner introuvable');
    }

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/logements')),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer ${session.token}',
      },
      body: jsonEncode({
        'title': title.trim(),
        'city': city.trim(),
        'location': (location?.trim().isNotEmpty ?? false)
            ? location!.trim()
            : city.trim(),
        'price': price,
        'description': description.trim(),
        'details': _mapType(type),
        'address': address?.trim(),
        'durationPreference': durationPreference?.trim(),
        'availableFrom': availableFrom?.trim(),
        'availableTo': availableTo?.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'availableNow': availableNow,
        'smokingAllowed': smokingAllowed,
        'petsAllowed': petsAllowed,
        'imagesBase64': images
            .map(
              (image) => {
                'fileName': image.fileName,
                'mimeType': image.mimeType ?? 'image/png',
                'imageBase64': base64Encode(image.bytes),
              },
            )
            .toList(),
      }),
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
