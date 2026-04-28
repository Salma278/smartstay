import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/logement/domain/repositories/owner_listing_repository.dart';

class CreateOwnerListingUseCase {
  const CreateOwnerListingUseCase(this._repository);
  final OwnerListingRepository _repository;

  Future<Map<String, dynamic>> call({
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
    required String preferredGender,
    required bool availableNow,
    required bool smokingAllowed,
    required bool petsAllowed,
    required List<String> amenities,
    required List<String> houseRules,
    required List<PickedImageData> images,
  }) {
    return _repository.createListing(
      title: title,
      city: city,
      wilaya: wilaya,
      type: type,
      price: price,
      description: description,
      rooms: rooms,
      location: location,
      address: address,
      durationPreference: durationPreference,
      availableFrom: availableFrom,
      availableTo: availableTo,
      campusDistanceKm: campusDistanceKm,
      latitude: latitude,
      longitude: longitude,
      roommateCount: roommateCount,
      preferredGender: preferredGender,
      availableNow: availableNow,
      smokingAllowed: smokingAllowed,
      petsAllowed: petsAllowed,
      amenities: amenities,
      houseRules: houseRules,
      images: images,
    );
  }
}
