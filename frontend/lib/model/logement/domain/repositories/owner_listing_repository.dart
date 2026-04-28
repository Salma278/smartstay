import 'package:smartstay/core/utils/picked_image_data.dart';

abstract class OwnerListingRepository {
  Future<Map<String, dynamic>> createListing({
    required String title,
    required String city,
    String? wilaya,
    required String type,
    required int price,
    required String description,
    int? rooms,
    String? location,
    String? address,
    String? durationPreference,
    String? availableFrom,
    String? availableTo,
    double? campusDistanceKm,
    double? latitude,
    double? longitude,
    int? roommateCount,
    String preferredGender,
    bool availableNow,
    bool smokingAllowed,
    bool petsAllowed,
    List<String> amenities,
    List<String> houseRules,
    List<PickedImageData> images,
  });

  Future<List<Map<String, dynamic>>> fetchMyListings();

  Future<Map<String, dynamic>> updateListing({
    required int logementId,
    required Map<String, dynamic> data,
    List<PickedImageData> selectedImages,
  });

  Future<Map<String, dynamic>> requestDeleteListing({
    required int logementId,
    required String reason,
    String? customReason,
  });

  Future<Map<String, dynamic>> addListingImages({
    required int logementId,
    required List<PickedImageData> images,
  });

  Future<Map<String, dynamic>> replaceListingImage({
    required int logementId,
    required int imageId,
    required PickedImageData image,
  });

  Future<Map<String, dynamic>> deleteListingImage({
    required int logementId,
    required int imageId,
  });
}
