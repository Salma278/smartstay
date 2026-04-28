import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/logement/domain/repositories/owner_listing_repository.dart';

class UpdateOwnerListingInput {
  const UpdateOwnerListingInput({
    required this.logementId,
    required this.data,
    this.selectedImages = const [],
  });

  final int logementId;
  final Map<String, dynamic> data;
  final List<PickedImageData> selectedImages;
}

class UpdateOwnerListingUseCase {
  const UpdateOwnerListingUseCase(this._repository);

  final OwnerListingRepository _repository;

  Future<Map<String, dynamic>> call(UpdateOwnerListingInput input) {
    return _repository.updateListing(
      logementId: input.logementId,
      data: input.data,
      selectedImages: input.selectedImages,
    );
  }
}
