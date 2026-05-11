import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

class FilterPropertiesUseCase {
  List<Property> call(List<Property> properties, PropertyFilter filter) {
    final query = _normalizeText(filter.searchText);
    final filtered = properties.where((property) {
      final propertyType = _normalizeType(property.type);
      final selectedCategory = _normalizeType(filter.selectedCategory);
      final selectedFilterType = _normalizeType(filter.selectedFilterType);

      final matchesSearch = _matchesSearch(property, query);
      final matchesCategory =
          selectedCategory == 'all' || propertyType == selectedCategory;

      final matchesCity =
          filter.selectedCity == null ||
          _normalizeText(property.lieu) == _normalizeText(filter.selectedCity);

      final matchesType =
          selectedFilterType == null || propertyType == selectedFilterType;

      final hasCustomMaxPrice = filter.maxPrice < 1000;
      final matchesPrice =
          property.prix >= filter.minPrice &&
          (!hasCustomMaxPrice || property.prix <= filter.maxPrice);
      final matchesRooms =
          filter.minRooms <= 0 ||
          (property.rooms != null && property.rooms! >= filter.minRooms);
      final matchesRating = property.note >= filter.minRating;
      final matchesAvailableNow =
          !filter.availableNowOnly || property.availableNow;
      final matchesCampusDistance =
          filter.maxCampusDistanceKm == null ||
          (property.campusDistanceKm != null &&
              property.campusDistanceKm! <= filter.maxCampusDistanceKm!);
      final matchesAmenities = filter.requiredAmenities.every(
        (amenity) => property.amenities.any(
          (value) => _normalizeText(value) == _normalizeText(amenity),
        ),
      );
      final matchesRoommates =
          filter.roommateCount == null ||
          (property.roommateCount != null &&
              property.roommateCount! >= filter.roommateCount!);
      final matchesGender =
          filter.preferredGender == 'any' ||
          property.preferredGender == 'any' ||
          property.preferredGender == filter.preferredGender;
      final matchesSmoking =
          !filter.nonSmokingOnly || property.smokingAllowed == false;
      final matchesDates = _matchesDateRange(
        property,
        startDate: filter.startDate,
        endDate: filter.endDate,
      );
      final matchesMapBounds = _matchesMapBounds(property, filter);

      return matchesSearch &&
          matchesCategory &&
          matchesCity &&
          matchesType &&
          matchesPrice &&
          matchesRooms &&
          matchesRating &&
          matchesAvailableNow &&
          matchesCampusDistance &&
          matchesAmenities &&
          matchesRoommates &&
          matchesGender &&
          matchesSmoking &&
          matchesDates &&
          matchesMapBounds;
    }).toList();

    filtered.sort((a, b) {
      switch (filter.sortBy) {
        case PropertySort.priceLowToHigh:
          return a.prix.compareTo(b.prix);
        case PropertySort.priceHighToLow:
          return b.prix.compareTo(a.prix);
        case PropertySort.distanceToCampus:
          final aDistance = a.campusDistanceKm ?? double.infinity;
          final bDistance = b.campusDistanceKm ?? double.infinity;
          return aDistance.compareTo(bDistance);
        case PropertySort.topRated:
          return b.note.compareTo(a.note);
        case PropertySort.relevance:
          return 0;
      }
    });

    if (filtered.isEmpty &&
        _normalizeType(filter.selectedCategory) == 'colocation') {
      final relaxed = properties.where((property) {
        final matchesSearch = _matchesSearch(property, query);
        final isColocation = _normalizeType(property.type) == 'colocation';
        return matchesSearch &&
            isColocation &&
            _matchesMapBounds(property, filter);
      }).toList();
      relaxed.sort((a, b) => b.prix.compareTo(a.prix));
      return relaxed;
    }

    return filtered;
  }

  bool _matchesSearch(Property property, String query) {
    final propertyType = _normalizeType(property.type) ?? '';

    if (query.isEmpty || _isGenericHousingQuery(query)) {
      return true;
    }

    if (_isClassicRentalQuery(query)) {
      return propertyType != 'colocation';
    }

    final searchableText = _normalizeText(
      [
        property.nom,
        property.lieu,
        property.type,
        property.description,
        property.distance,
        property.address ?? '',
        '${property.prix}',
        propertyType,
        ...property.facilities,
        ...property.amenities,
        ...property.rules,
        ..._typeAliases(propertyType),
      ].join(' '),
    );

    return searchableText.contains(query);
  }

  bool _isGenericHousingQuery(String query) {
    return const {
      'all',
      'tout',
      'tous',
      'logement',
      'logements',
      'annonce',
      'annonces',
      'habitation',
      'habitations',
      'maison',
      'maisons',
      'loyer',
    }.contains(query);
  }

  bool _isClassicRentalQuery(String query) {
    return const {'location', 'locations'}.contains(query);
  }

  Set<String> _typeAliases(String normalizedType) {
    switch (normalizedType) {
      case 'appartement':
        return const {'appartement', 'appart', 'apartment', 'flat'};
      case 'colocation':
        return const {'colocation', 'coloc', 'roommate', 'shared'};
      case 'studio':
        return const {'studio'};
      case 'chambre':
        return const {'chambre', 'room'};
      default:
        return const {};
    }
  }

  String? _normalizeType(String? value) {
    final normalized = _normalizeText(value);
    switch (normalized) {
      case '':
        return null;
      case 'all':
      case 'tout':
      case 'tous':
        return 'all';
      case 'studio':
        return 'studio';
      case 'colocation':
      case 'coloc':
        return 'colocation';
      case 'appartement':
      case 'appart':
      case 'apartment':
      case 'flat':
        return 'appartement';
      case 'chambre':
      case 'room':
        return 'chambre';
      default:
        return normalized;
    }
  }

  String _normalizeText(String? value) {
    var text = (value ?? '').trim().toLowerCase();
    text = text
        .replaceAll(RegExp('[\u00e0\u00e1\u00e2\u00e3\u00e4\u00e5]'), 'a')
        .replaceAll(RegExp('[\u00e7]'), 'c')
        .replaceAll(RegExp('[\u00e8\u00e9\u00ea\u00eb]'), 'e')
        .replaceAll(RegExp('[\u00ec\u00ed\u00ee\u00ef]'), 'i')
        .replaceAll(RegExp('[\u00f1]'), 'n')
        .replaceAll(RegExp('[\u00f2\u00f3\u00f4\u00f5\u00f6]'), 'o')
        .replaceAll(RegExp('[\u00f9\u00fa\u00fb\u00fc]'), 'u')
        .replaceAll(RegExp('[\u00fd\u00ff]'), 'y')
        .replaceAll(RegExp(r'\s+'), ' ');
    return text;
  }

  bool _matchesMapBounds(Property property, PropertyFilter filter) {
    final hasBounds =
        filter.minLat != null ||
        filter.maxLat != null ||
        filter.minLng != null ||
        filter.maxLng != null;
    if (!hasBounds) return true;

    final lat = property.latitude;
    final lng = property.longitude;
    if (lat == null || lng == null) return false;
    if (filter.minLat != null && lat < filter.minLat!) return false;
    if (filter.maxLat != null && lat > filter.maxLat!) return false;
    if (filter.minLng != null && lng < filter.minLng!) return false;
    if (filter.maxLng != null && lng > filter.maxLng!) return false;
    return true;
  }

  bool _matchesDateRange(
    Property property, {
    DateTime? startDate,
    DateTime? endDate,
  }) {
    if (startDate == null && endDate == null) {
      return true;
    }

    final availableFrom = _parseDate(property.availableFrom);
    final availableTo = _parseDate(property.availableTo);

    if (startDate != null &&
        availableFrom != null &&
        availableFrom.isAfter(_dateOnly(startDate))) {
      return false;
    }

    if (endDate != null &&
        availableTo != null &&
        availableTo.isBefore(_dateOnly(endDate))) {
      return false;
    }

    return true;
  }

  DateTime? _parseDate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null) {
      return null;
    }
    return _dateOnly(parsed);
  }

  DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }
}
