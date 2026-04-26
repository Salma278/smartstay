import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

class FilterPropertiesUseCase {
  List<Property> call(List<Property> properties, PropertyFilter filter) {
    final query = filter.searchText.trim().toLowerCase();
    final filtered = properties.where((property) {
      final matchesSearch =
          query.isEmpty ||
          property.nom.toLowerCase().contains(query) ||
          property.lieu.toLowerCase().contains(query) ||
          property.type.toLowerCase().contains(query) ||
          property.description.toLowerCase().contains(query);

      final matchesCategory =
          filter.selectedCategory == 'All' ||
          property.type.toLowerCase() == filter.selectedCategory.toLowerCase();

      final matchesCity =
          filter.selectedCity == null || property.lieu == filter.selectedCity;

      final matchesType =
          filter.selectedFilterType == null ||
          property.type == filter.selectedFilterType;

      final matchesPrice =
          property.prix >= filter.minPrice && property.prix <= filter.maxPrice;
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
          (value) => value.toLowerCase() == amenity.toLowerCase(),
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
          matchesDates;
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

    return filtered;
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
