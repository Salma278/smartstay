class PropertyFilter {
  const PropertyFilter({
    this.searchText = '',
    this.selectedCategory = 'All',
    this.selectedCity,
    this.selectedFilterType,
    this.maxPrice = 1000,
    this.minRating = 0,
  });

  final String searchText;
  final String selectedCategory;
  final String? selectedCity;
  final String? selectedFilterType;
  final double maxPrice;
  final double minRating;

  PropertyFilter copyWith({
    String? searchText,
    String? selectedCategory,
    String? selectedCity,
    bool clearSelectedCity = false,
    String? selectedFilterType,
    bool clearSelectedFilterType = false,
    double? maxPrice,
    double? minRating,
  }) {
    return PropertyFilter(
      searchText: searchText ?? this.searchText,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      selectedCity: clearSelectedCity
          ? null
          : (selectedCity ?? this.selectedCity),
      selectedFilterType: clearSelectedFilterType
          ? null
          : (selectedFilterType ?? this.selectedFilterType),
      maxPrice: maxPrice ?? this.maxPrice,
      minRating: minRating ?? this.minRating,
    );
  }
}
