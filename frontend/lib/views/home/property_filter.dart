class PropertyFilter {
  const PropertyFilter({
    this.searchText = '',
    this.selectedCategory = 'All',
    this.selectedCity,
    this.selectedFilterType,
    this.minPrice = 0,
    this.maxPrice = 1000,
    this.minRooms = 0,
    this.minRating = 0,
    this.availableNowOnly = false,
    this.startDate,
    this.endDate,
    this.minLat,
    this.maxLat,
    this.minLng,
    this.maxLng,
    this.maxCampusDistanceKm,
    this.requiredAmenities = const [],
    this.roommateCount,
    this.preferredGender = 'any',
    this.nonSmokingOnly = false,
    this.sortBy = PropertySort.relevance,
  });

  final String searchText;
  final String selectedCategory;
  final String? selectedCity;
  final String? selectedFilterType;
  final double minPrice;
  final double maxPrice;
  final int minRooms;
  final double minRating;
  final bool availableNowOnly;
  final DateTime? startDate;
  final DateTime? endDate;
  final double? minLat;
  final double? maxLat;
  final double? minLng;
  final double? maxLng;
  final double? maxCampusDistanceKm;
  final List<String> requiredAmenities;
  final int? roommateCount;
  final String preferredGender;
  final bool nonSmokingOnly;
  final PropertySort sortBy;

  PropertyFilter copyWith({
    String? searchText,
    String? selectedCategory,
    String? selectedCity,
    bool clearSelectedCity = false,
    String? selectedFilterType,
    bool clearSelectedFilterType = false,
    double? minPrice,
    double? maxPrice,
    int? minRooms,
    double? minRating,
    bool? availableNowOnly,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    double? minLat,
    bool clearMinLat = false,
    double? maxLat,
    bool clearMaxLat = false,
    double? minLng,
    bool clearMinLng = false,
    double? maxLng,
    bool clearMaxLng = false,
    double? maxCampusDistanceKm,
    bool clearMaxCampusDistanceKm = false,
    List<String>? requiredAmenities,
    int? roommateCount,
    bool clearRoommateCount = false,
    String? preferredGender,
    bool? nonSmokingOnly,
    PropertySort? sortBy,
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
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      minRooms: minRooms ?? this.minRooms,
      minRating: minRating ?? this.minRating,
      availableNowOnly: availableNowOnly ?? this.availableNowOnly,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      minLat: clearMinLat ? null : (minLat ?? this.minLat),
      maxLat: clearMaxLat ? null : (maxLat ?? this.maxLat),
      minLng: clearMinLng ? null : (minLng ?? this.minLng),
      maxLng: clearMaxLng ? null : (maxLng ?? this.maxLng),
      maxCampusDistanceKm: clearMaxCampusDistanceKm
          ? null
          : (maxCampusDistanceKm ?? this.maxCampusDistanceKm),
      requiredAmenities: requiredAmenities ?? this.requiredAmenities,
      roommateCount: clearRoommateCount
          ? null
          : (roommateCount ?? this.roommateCount),
      preferredGender: preferredGender ?? this.preferredGender,
      nonSmokingOnly: nonSmokingOnly ?? this.nonSmokingOnly,
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

enum PropertySort {
  relevance,
  priceLowToHigh,
  priceHighToLow,
  distanceToCampus,
  topRated,
}
