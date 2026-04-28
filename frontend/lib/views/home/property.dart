class Property {
  Property({
    required this.id,
    required this.logementId,
    required this.nom,
    required this.type,
    required this.lieu,
    required this.prix,
    required this.note,
    required this.imageUrl,
    this.imageUrls = const [],
    required this.description,
    required this.distance,
    required this.facilities,
    this.favorite = false,
    this.favoriteId,
    this.ownerId,
    this.address,
    this.availableNow = false,
    this.availableFrom,
    this.availableTo,
    this.visitAvailabilityStartTime = '08:00',
    this.visitAvailabilityEndTime = '20:00',
    this.visitSlotDurationMinutes = 60,
    this.visitAvailabilityEnabled = true,
    this.rules = const [],
    this.latitude,
    this.longitude,
    this.rooms,
    this.campusDistanceKm,
    this.roommateCount,
    this.preferredGender = 'any',
    this.smokingAllowed = false,
    this.petsAllowed = false,
    this.amenities = const [],
    this.reviewCount = 0,
    this.isColocationPost = false,
    this.colocationPostId,
  });

  final String id;
  final int logementId;
  final String nom;
  final String type;
  final String lieu;
  final int prix;
  final double note;
  final String imageUrl;
  final List<String> imageUrls;
  final String description;
  final String distance;
  final List<String> facilities;
  final List<String> rules;
  final int? favoriteId;
  final int? ownerId;
  final String? address;
  final bool availableNow;
  final String? availableFrom;
  final String? availableTo;
  final String visitAvailabilityStartTime;
  final String visitAvailabilityEndTime;
  final int visitSlotDurationMinutes;
  final bool visitAvailabilityEnabled;
  final double? latitude;
  final double? longitude;
  final int? rooms;
  final double? campusDistanceKm;
  final int? roommateCount;
  final String preferredGender;
  final bool smokingAllowed;
  final bool petsAllowed;
  final List<String> amenities;
  final int reviewCount;
  final bool isColocationPost;
  final int? colocationPostId;
  bool favorite;

  Property copyWith({
    String? id,
    int? logementId,
    String? nom,
    String? type,
    String? lieu,
    int? prix,
    double? note,
    String? imageUrl,
    List<String>? imageUrls,
    String? description,
    String? distance,
    List<String>? facilities,
    bool? favorite,
    int? favoriteId,
    bool clearFavoriteId = false,
    int? ownerId,
    String? address,
    bool? availableNow,
    String? availableFrom,
    String? availableTo,
    String? visitAvailabilityStartTime,
    String? visitAvailabilityEndTime,
    int? visitSlotDurationMinutes,
    bool? visitAvailabilityEnabled,
    List<String>? rules,
    double? latitude,
    double? longitude,
    int? rooms,
    double? campusDistanceKm,
    int? roommateCount,
    String? preferredGender,
    bool? smokingAllowed,
    bool? petsAllowed,
    List<String>? amenities,
    int? reviewCount,
    bool? isColocationPost,
    int? colocationPostId,
  }) {
    return Property(
      id: id ?? this.id,
      logementId: logementId ?? this.logementId,
      nom: nom ?? this.nom,
      type: type ?? this.type,
      lieu: lieu ?? this.lieu,
      prix: prix ?? this.prix,
      note: note ?? this.note,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      description: description ?? this.description,
      distance: distance ?? this.distance,
      facilities: facilities ?? this.facilities,
      favorite: favorite ?? this.favorite,
      favoriteId: clearFavoriteId ? null : (favoriteId ?? this.favoriteId),
      ownerId: ownerId ?? this.ownerId,
      address: address ?? this.address,
      availableNow: availableNow ?? this.availableNow,
      availableFrom: availableFrom ?? this.availableFrom,
      availableTo: availableTo ?? this.availableTo,
      visitAvailabilityStartTime:
          visitAvailabilityStartTime ?? this.visitAvailabilityStartTime,
      visitAvailabilityEndTime:
          visitAvailabilityEndTime ?? this.visitAvailabilityEndTime,
      visitSlotDurationMinutes:
          visitSlotDurationMinutes ?? this.visitSlotDurationMinutes,
      visitAvailabilityEnabled:
          visitAvailabilityEnabled ?? this.visitAvailabilityEnabled,
      rules: rules ?? this.rules,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      rooms: rooms ?? this.rooms,
      campusDistanceKm: campusDistanceKm ?? this.campusDistanceKm,
      roommateCount: roommateCount ?? this.roommateCount,
      preferredGender: preferredGender ?? this.preferredGender,
      smokingAllowed: smokingAllowed ?? this.smokingAllowed,
      petsAllowed: petsAllowed ?? this.petsAllowed,
      amenities: amenities ?? this.amenities,
      reviewCount: reviewCount ?? this.reviewCount,
      isColocationPost: isColocationPost ?? this.isColocationPost,
      colocationPostId: colocationPostId ?? this.colocationPostId,
    );
  }
}

class PropertyReview {
  const PropertyReview({
    required this.id,
    required this.rating,
    required this.authorName,
    this.logementId,
    this.comment,
  });

  final int id;
  final int rating;
  final String authorName;
  final int? logementId;
  final String? comment;
}

class PropertyReviewCollection {
  const PropertyReviewCollection({
    required this.totalReviews,
    required this.averageRating,
    required this.reviews,
  });

  final int totalReviews;
  final double? averageRating;
  final List<PropertyReview> reviews;
}
