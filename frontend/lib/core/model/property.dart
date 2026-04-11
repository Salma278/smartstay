class PropertyImageRef {
  final int id;
  final String url;

  const PropertyImageRef({required this.id, required this.url});
}

class Property {
  final int id;
  final String image;
  final List<String> images;
  final List<PropertyImageRef> imageRefs;
  final String title;
  final int prix;
  final String lieu;
  bool favorite;
  final double note;
  final String description;
  final String type;
  final double lat;
  final double lng;
  final int reviewsCount;
  final int favoritesCount;
  final String? availableFrom;
  final String? availableTo;
  final int rooms;

  Property({
    required this.id,
    required this.image,
    required this.images,
    required this.imageRefs,
    required this.title,
    required this.prix,
    required this.lieu,
    required this.favorite,
    required this.note,
    required this.description,
    required this.type,
    required this.lat,
    required this.lng,
    required this.reviewsCount,
    required this.favoritesCount,
    required this.availableFrom,
    required this.availableTo,
    required this.rooms,
  });
}
