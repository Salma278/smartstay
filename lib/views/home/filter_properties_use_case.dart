import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

class FilterPropertiesUseCase {
  List<Property> call(List<Property> properties, PropertyFilter filter) {
    final query = filter.searchText.trim().toLowerCase();

    return properties.where((property) {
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

      final matchesPrice = property.prix <= filter.maxPrice;
      final matchesRating = property.note >= filter.minRating;

      return matchesSearch &&
          matchesCategory &&
          matchesCity &&
          matchesType &&
          matchesPrice &&
          matchesRating;
    }).toList();
  }
}
