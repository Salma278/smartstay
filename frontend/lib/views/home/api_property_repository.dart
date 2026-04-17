import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/model/auth%202/data/repositories/api_auth_repository.dart';
import 'package:smartstay/views/home/property.dart';

class ApiPropertyRepository {
  ApiPropertyRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<List<Property>> fetchProperties() async {
    final session = await _authRepository.getSavedSession();
    final token = session?.token;

    final logementsResponse = await http.get(
      Uri.parse(AppSetting.apiUrl('/logements?pageSize=100')),
      headers: _headers(token: token),
    );
    final logementsBody = _decodeBody(logementsResponse);
    _ensureSuccess(logementsResponse, logementsBody);

    final logements = (logementsBody['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final favoritesByLogementId = token == null || session?.isOwner == true
        ? <int, int>{}
        : await _fetchFavoriteMap(token);

    return logements
        .map((item) => _mapLogementToProperty(item, favoritesByLogementId))
        .toList();
  }

  Future<Property> toggleFavorite(Property property) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session introuvable');
    }

    if (session.isOwner) {
      throw Exception('Les favoris sont disponibles pour les etudiants');
    }

    if (property.favorite) {
      final response = await http.delete(
        Uri.parse(AppSetting.apiUrl('/favorites/logement/${property.logementId}')),
        headers: _headers(token: session.token),
      );
      final body = _decodeBody(response);
      _ensureSuccess(response, body);
      return property.copyWith(favorite: false, clearFavoriteId: true);
    }

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/favorites')),
      headers: _headers(token: session.token),
      body: jsonEncode({'logementId': property.logementId}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    return property.copyWith(
      favorite: true,
      favoriteId: _parseInt(data['id']),
    );
  }

  Future<Map<int, int>> _fetchFavoriteMap(String token) async {
    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/favorites?pageSize=100')),
      headers: _headers(token: token),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final favorites = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();

    final map = <int, int>{};
    for (final item in favorites) {
      final favoriteId = _parseInt(item['id']);
      final logement = item['logement'] as Map<String, dynamic>? ?? const {};
      final logementId = _parseInt(logement['id']);
      if (favoriteId > 0 && logementId > 0) {
        map[logementId] = favoriteId;
      }
    }
    return map;
  }

  Property _mapLogementToProperty(
    Map<String, dynamic> item,
    Map<int, int> favoritesByLogementId,
  ) {
    final logementId = _parseInt(item['id']);
    final images = (item['images'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final reviews = (item['reviews'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final owner = item['owner'] as Map<String, dynamic>? ?? const {};
    final favoriteId = favoritesByLogementId[logementId];

    return Property(
      id: logementId.toString(),
      logementId: logementId,
      favoriteId: favoriteId,
      ownerId: _parseInt(owner['id']),
      nom: item['title']?.toString() ?? 'Logement',
      type: _mapType(item['details']?.toString()),
      lieu:
          item['city']?.toString().trim().isNotEmpty == true
              ? item['city'].toString()
              : item['location']?.toString() ?? 'Localisation indisponible',
      prix: _parseInt(item['price']),
      note: _averageRating(reviews),
      imageUrl: _imageUrl(images),
      imageUrls: _imageUrls(images),
      description: item['description']?.toString() ?? 'Aucune description',
      distance: _distanceLabel(item),
      facilities: _facilities(item),
      favorite: favoriteId != null,
      rules: _rules(item),
      address: item['address']?.toString(),
      availableNow: item['availableNow'] == true,
    );
  }

  Map<String, String> _headers({String? token}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    return headers;
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) {
      return const {};
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return const {};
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

  int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _averageRating(List<Map<String, dynamic>> reviews) {
    if (reviews.isEmpty) {
      return 0;
    }

    final total = reviews.fold<double>(
      0,
      (sum, item) => sum + (double.tryParse(item['rating']?.toString() ?? '0') ?? 0),
    );
    return total / reviews.length;
  }

  String _imageUrl(List<Map<String, dynamic>> images) {
    if (images.isEmpty) {
      return '';
    }

    final url = images.first['url']?.toString() ?? '';
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }

    if (url.isEmpty) {
      return '';
    }

    return '${AppSetting.baseUrl}${url.startsWith('/') ? '' : '/'}$url';
  }

  List<String> _imageUrls(List<Map<String, dynamic>> images) {
    return images
        .map((image) => image['url']?.toString() ?? '')
        .where((url) => url.trim().isNotEmpty)
        .map((url) {
          if (url.startsWith('http://') || url.startsWith('https://')) {
            return url;
          }
          return '${AppSetting.baseUrl}${url.startsWith('/') ? '' : '/'}$url';
        })
        .toList();
  }

  String _mapType(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'studio':
        return 'Studio';
      case 'colocation':
        return 'Colocation';
      case 'appartement':
        return 'Appartement';
      default:
        return 'Logement';
    }
  }

  String _distanceLabel(Map<String, dynamic> item) {
    final availableNow = item['availableNow'] == true;
    if (availableNow) {
      return 'Disponible maintenant';
    }

    final availableFrom = item['availableFrom']?.toString();
    if (availableFrom != null && availableFrom.isNotEmpty) {
      return 'Disponible dès $availableFrom';
    }

    return 'Disponibilité à confirmer';
  }

  List<String> _facilities(Map<String, dynamic> item) {
    final facilities = <String>[];

    if (item['rooms'] != null) {
      facilities.add('${_parseInt(item['rooms'])} chambres');
    }
    if (item['smokingAllowed'] == true) {
      facilities.add('Fumeur accepté');
    }
    if (item['petsAllowed'] == true) {
      facilities.add('Animaux acceptés');
    }
    final cleanliness = item['cleanlinessLevel']?.toString();
    if (cleanliness != null && cleanliness.isNotEmpty) {
      facilities.add('Propreté $cleanliness');
    }
    final gender = item['preferredGender']?.toString();
    if (gender != null && gender.isNotEmpty && gender != 'any') {
      facilities.add(gender == 'male' ? 'Garçons' : 'Filles');
    }

    return facilities;
  }

  List<String> _rules(Map<String, dynamic> item) {
    final rules = <String>[];

    if (item['smokingAllowed'] == false) {
      rules.add('Non fumeur');
    }
    if (item['petsAllowed'] == false) {
      rules.add('Pas d\'animaux');
    }
    final duration = item['durationPreference']?.toString();
    if (duration != null && duration.isNotEmpty) {
      rules.add('Durée souhaitée: $duration');
    }

    return rules;
  }
}
