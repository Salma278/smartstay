import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/views/home/property_filter.dart';
import 'package:smartstay/views/home/property.dart';

class ApiPropertyRepository {
  ApiPropertyRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<List<Property>> fetchProperties({PropertyFilter? filter}) async {
    final session = await _authRepository.getSavedSession();
    final token = session?.token;
    final queryParameters = <String, String>{'pageSize': '100'};

    final activeFilter = filter;
    if (activeFilter != null) {
      if (activeFilter.searchText.trim().isNotEmpty) {
        queryParameters['search'] = activeFilter.searchText.trim();
      }
      if (activeFilter.selectedCity?.trim().isNotEmpty == true) {
        queryParameters['location'] = activeFilter.selectedCity!.trim();
      }
      if (activeFilter.selectedFilterType?.trim().isNotEmpty == true) {
        queryParameters['details'] = _mapTypeToApi(
          activeFilter.selectedFilterType!,
        );
      }
      if (activeFilter.maxPrice < 1000) {
        queryParameters['maxPrice'] = activeFilter.maxPrice.toInt().toString();
      }
      if (activeFilter.minPrice > 0) {
        queryParameters['minPrice'] = activeFilter.minPrice.toInt().toString();
      }
      if (activeFilter.minRooms > 0) {
        queryParameters['rooms'] = activeFilter.minRooms.toString();
      }
      if (activeFilter.availableNowOnly) {
        queryParameters['availableNow'] = 'true';
      }
      if (activeFilter.startDate != null) {
        queryParameters['startDate'] = _formatDate(activeFilter.startDate!);
      }
      if (activeFilter.endDate != null) {
        queryParameters['endDate'] = _formatDate(activeFilter.endDate!);
      }
      if (activeFilter.minLat != null) {
        queryParameters['minLat'] = activeFilter.minLat!.toString();
      }
      if (activeFilter.maxLat != null) {
        queryParameters['maxLat'] = activeFilter.maxLat!.toString();
      }
      if (activeFilter.minLng != null) {
        queryParameters['minLng'] = activeFilter.minLng!.toString();
      }
      if (activeFilter.maxLng != null) {
        queryParameters['maxLng'] = activeFilter.maxLng!.toString();
      }
      if (activeFilter.maxCampusDistanceKm != null) {
        queryParameters['maxDistance'] = activeFilter.maxCampusDistanceKm!
            .toString();
      }
      if (activeFilter.roommateCount != null) {
        queryParameters['roommateCount'] = activeFilter.roommateCount!
            .toString();
      }
      if (activeFilter.preferredGender != 'any') {
        queryParameters['preferredGender'] = activeFilter.preferredGender;
      }
      if (activeFilter.nonSmokingOnly) {
        queryParameters['smokingAllowed'] = 'false';
      }
      if (activeFilter.requiredAmenities.isNotEmpty) {
        queryParameters['amenities'] = activeFilter.requiredAmenities.join(',');
      }
    }

    List<Property> mappedLogements = const [];
    try {
      final logementsResponse = await http.get(
        Uri.parse(
          AppSetting.apiUrl('/logements'),
        ).replace(queryParameters: queryParameters),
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

      mappedLogements = logements
          .map((item) => _mapLogementToProperty(item, favoritesByLogementId))
          .toList();
    } catch (_) {
      mappedLogements = const [];
    }
    final mappedColocationPosts = await _fetchApprovedColocationProperties(
      session: session,
      token: token,
    );

    return [...mappedColocationPosts, ...mappedLogements];
  }

  Future<Property> fetchPropertyById(int logementId) async {
    final session = await _authRepository.getSavedSession();
    final token = session?.token;

    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/logements/$logementId')),
      headers: _headers(token: token),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final item = body['data'] as Map<String, dynamic>? ?? body;
    final favoritesByLogementId = token == null || session?.isOwner == true
        ? <int, int>{}
        : await _fetchFavoriteMap(token);

    return _mapLogementToProperty(item, favoritesByLogementId);
  }

  Future<PropertyReviewCollection> fetchPropertyReviews(int logementId) async {
    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/reviews/logement/$logementId')),
      headers: _headers(),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final items = (data['reviews'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return PropertyReviewCollection(
      totalReviews: _parseInt(data['totalReviews']),
      averageRating: _parseDouble(data['averageRating']),
      reviews: items.map(_mapPropertyReview).toList(),
    );
  }

  Future<PropertyReview?> fetchMyPropertyReview(int logementId) async {
    final session = await _requireSession();
    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/reviews/my-reviews')),
      headers: _headers(token: session.token),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final items = (data['reviews'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();

    for (final item in items) {
      final review = _mapPropertyReview(item);
      if (review.logementId == logementId) {
        return review;
      }
    }

    return null;
  }

  Future<void> createPropertyReview({
    required int logementId,
    required int rating,
    String? comment,
  }) async {
    final session = await _requireSession();
    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/reviews')),
      headers: _headers(token: session.token),
      body: jsonEncode({
        'reviewType': 'logement',
        'logementId': logementId,
        'rating': rating,
        'comment': comment?.trim(),
      }),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> updateReview({
    required int reviewId,
    required int rating,
    String? comment,
  }) async {
    final session = await _requireSession();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reviews/$reviewId')),
      headers: _headers(token: session.token),
      body: jsonEncode({'rating': rating, 'comment': comment?.trim()}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<Property> toggleFavorite(Property property) async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }

    if (session.isOwner) {
      throw Exception('Les favoris sont disponibles pour les etudiants');
    }

    if (property.favorite) {
      final response = await http.delete(
        Uri.parse(
          AppSetting.apiUrl('/favorites/logement/${property.logementId}'),
        ),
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
    return property.copyWith(favorite: true, favoriteId: _parseInt(data['id']));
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

  Future<List<Property>> _fetchApprovedColocationProperties({
    required AuthSession? session,
    required String? token,
  }) async {
    try {
      final activeResponse = await http.get(
        Uri.parse(AppSetting.apiUrl('/colocation-posts')),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );
      final activeBody = _decodeBody(activeResponse);
      final mergedById = <int, Map<String, dynamic>>{};

      if (activeResponse.statusCode >= 200 && activeResponse.statusCode < 300) {
        final activeItems = (activeBody['data'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>();
        for (final item in activeItems) {
          final id = _parseInt(item['id']);
          if (id > 0) {
            mergedById[id] = item;
          }
        }
      }

      if (session?.isStudent == true &&
          token != null &&
          token.trim().isNotEmpty) {
        final mineResponse = await http.get(
          Uri.parse(AppSetting.apiUrl('/colocation-posts/me')),
          headers: _headers(token: token),
        );
        final mineBody = _decodeBody(mineResponse);
        if (mineResponse.statusCode >= 200 && mineResponse.statusCode < 300) {
          final myItems = (mineBody['data'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>();
          for (final item in myItems) {
            final id = _parseInt(item['id']);
            if (id > 0) {
              mergedById[id] = item;
            }
          }
        }
      }

      return mergedById.values.map(_mapColocationPostToProperty).toList();
    } catch (_) {
      return const [];
    }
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
    final visitAvailability =
        item['visitAvailability'] as Map<String, dynamic>? ?? const {};
    final visitStart =
        visitAvailability['startTime']?.toString().trim().isNotEmpty == true
        ? visitAvailability['startTime'].toString().trim()
        : '08:00';
    final visitEnd =
        visitAvailability['endTime']?.toString().trim().isNotEmpty == true
        ? visitAvailability['endTime'].toString().trim()
        : '20:00';
    final visitDuration =
        int.tryParse(
          visitAvailability['slotDurationMinutes']?.toString() ?? '',
        ) ??
        60;
    final visitEnabled = visitAvailability['enabled'] != false;
    final favoriteId = favoritesByLogementId[logementId];

    return Property(
      id: logementId.toString(),
      logementId: logementId,
      favoriteId: favoriteId,
      ownerId: _parseInt(owner['id']),
      nom: item['title']?.toString() ?? 'Logement',
      type: _mapType(item['details']?.toString()),
      lieu: item['city']?.toString().trim().isNotEmpty == true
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
      availableFrom: item['availableFrom']?.toString(),
      availableTo: item['availableTo']?.toString(),
      visitAvailabilityStartTime: visitStart,
      visitAvailabilityEndTime: visitEnd,
      visitSlotDurationMinutes: visitDuration <= 0 ? 60 : visitDuration,
      visitAvailabilityEnabled: visitEnabled,
      latitude: _parseDouble(item['latitude']),
      longitude: _parseDouble(item['longitude']),
      rooms: _parseInt(item['rooms']) == 0 ? null : _parseInt(item['rooms']),
      campusDistanceKm: _parseDouble(item['campusDistanceKm']),
      roommateCount: _parseInt(item['roommateCount']) == 0
          ? null
          : _parseInt(item['roommateCount']),
      preferredGender: item['preferredGender']?.toString() ?? 'any',
      smokingAllowed: item['smokingAllowed'] == true,
      petsAllowed: item['petsAllowed'] == true,
      amenities: _amenities(item),
      reviewCount: reviews.length,
    );
  }

  Property _mapColocationPostToProperty(Map<String, dynamic> item) {
    final postId = _parseInt(item['id']);
    final budgetRaw = _parseDouble(item['budget']) ?? 0;
    final budget = budgetRaw <= 0 ? 0 : budgetRaw.round();
    final preferences =
        item['preferences'] as Map<String, dynamic>? ?? const {};
    final gender = preferences['gender']?.toString() ?? 'mixed';
    final smoker = preferences['smoker'] == true;
    final lifestyle = preferences['lifestyle']?.toString() ?? 'calme';
    final name = item['name']?.toString().trim();
    final city = item['city']?.toString().trim();
    final logementType = item['logementType']?.toString().trim();
    final colocationImages = _extractColocationImageUrls(item['images']);
    final coverImage = colocationImages.isNotEmpty
        ? colocationImages.first
        : '';

    return Property(
      id: 'colocation-$postId',
      logementId: -100000 - postId,
      nom: name?.isNotEmpty == true ? name! : 'Annonce colocation',
      type: 'Colocation',
      lieu: city?.isNotEmpty == true ? city! : 'Ville non précisée',
      prix: budget,
      note: 0,
      imageUrl: coverImage,
      imageUrls: colocationImages,
      description:
          item['description']?.toString() ?? 'Annonce colocation étudiante',
      distance: 'Profil étudiant',
      facilities: [
        _logementTypeLabel(logementType),
        _genderLabel(gender),
        _lifestyleLabel(lifestyle),
      ],
      rules: [smoker ? 'Fumeur: Oui' : 'Fumeur: Non'],
      availableNow: true,
      preferredGender: gender,
      smokingAllowed: smoker,
      amenities: const ['Colocation'],
      isColocationPost: true,
      colocationPostId: postId > 0 ? postId : null,
    );
  }

  List<String> _extractColocationImageUrls(dynamic rawImages) {
    final images = (rawImages as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final urls = <String>[];
    for (final image in images) {
      final url = _toAbsoluteUrl(image['url']?.toString());
      if (url != null && url.isNotEmpty) {
        urls.add(url);
        continue;
      }
      final b64 = image['imageBase64']?.toString().trim();
      if (b64 != null && b64.isNotEmpty) {
        final mime = image['mimeType']?.toString().trim().isNotEmpty == true
            ? image['mimeType'].toString().trim()
            : 'image/jpeg';
        urls.add('data:$mime;base64,$b64');
      }
    }
    return urls;
  }

  String? _toAbsoluteUrl(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    return '${AppSetting.baseUrl}${value.startsWith('/') ? '' : '/'}$value';
  }

  String _mapTypeToApi(String value) {
    switch (value.trim().toLowerCase()) {
      case 'studio':
        return 'studio';
      case 'colocation':
        return 'colocation';
      case 'appartement':
      case 'apartment':
        return 'appartement';
      default:
        return value.trim().toLowerCase();
    }
  }

  String _formatDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final month = normalized.month.toString().padLeft(2, '0');
    final day = normalized.day.toString().padLeft(2, '0');
    return '${normalized.year}-$month-$day';
  }

  Map<String, String> _headers({String? token}) {
    final headers = ApiAuthInterceptor.withAuthorization(
      headers: const <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      token: token,
    );

    return headers;
  }

  Future<AuthSession> _requireSession() async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    return session;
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
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/NavigatorScreen',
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

  int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  double? _parseDouble(dynamic value) {
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '');
  }

  double _averageRating(List<Map<String, dynamic>> reviews) {
    if (reviews.isEmpty) {
      return 0;
    }

    final total = reviews.fold<double>(
      0,
      (sum, item) =>
          sum + (double.tryParse(item['rating']?.toString() ?? '0') ?? 0),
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
    switch ((value ?? '').trim().toLowerCase()) {
      case 'studio':
        return 'Studio';
      case 'colocation':
        return 'Colocation';
      case 'appartement':
      case 'apartment':
      case 'appart':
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

  String _logementTypeLabel(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'studio':
        return 'Studio';
      case 'appartement':
        return 'Appartement';
      case 'chambre':
        return 'Chambre';
      default:
        return 'Colocation';
    }
  }

  String _genderLabel(String value) {
    switch (value.toLowerCase()) {
      case 'male':
        return 'Homme';
      case 'female':
        return 'Femme';
      default:
        return 'Mixte';
    }
  }

  String _lifestyleLabel(String value) {
    switch (value.toLowerCase()) {
      case 'sociable':
        return 'Sociable';
      case 'fetard':
        return 'Fêtard';
      default:
        return 'Calme';
    }
  }

  List<String> _facilities(Map<String, dynamic> item) {
    final facilities = <String>[];
    facilities.addAll(_amenities(item));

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

  List<String> _amenities(Map<String, dynamic> item) {
    final amenities = (item['amenities'] as List<dynamic>? ?? const [])
        .map((entry) => entry?.toString().trim() ?? '')
        .where((entry) => entry.isNotEmpty)
        .toList();
    return amenities;
  }

  List<String> _rules(Map<String, dynamic> item) {
    final rules = (item['houseRules'] as List<dynamic>? ?? const [])
        .map((entry) => entry?.toString().trim() ?? '')
        .where((entry) => entry.isNotEmpty)
        .toList();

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

  PropertyReview _mapPropertyReview(Map<String, dynamic> item) {
    final author =
        item['users_permissions_user'] as Map<String, dynamic>? ?? const {};
    final logement = item['logement'] as Map<String, dynamic>? ?? const {};
    return PropertyReview(
      id: _parseInt(item['id']),
      rating: _parseInt(item['rating']),
      authorName:
          author['username']?.toString() ??
          author['email']?.toString() ??
          'Utilisateur',
      logementId: _parseInt(logement['id']),
      comment: item['comment']?.toString(),
    );
  }
}
