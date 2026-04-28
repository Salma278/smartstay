import 'package:smartstay/core/utils/picked_image_data.dart';
import 'package:smartstay/model/logement/domain/repositories/owner_listing_repository.dart';

class AddOwnerListingImagesInput {
  const AddOwnerListingImagesInput({
    required this.logementId,
    required this.images,
  });

  final int logementId;
  final List<PickedImageData> images;
}

class ReplaceOwnerListingImageInput {
  const ReplaceOwnerListingImageInput({
    required this.logementId,
    required this.imageId,
    required this.image,
  });

  final int logementId;
  final int imageId;
  final PickedImageData image;
}

class DeleteOwnerListingImageInput {
  const DeleteOwnerListingImageInput({
    required this.logementId,
    required this.imageId,
  });

  final int logementId;
  final int imageId;
}

class ManageOwnerListingImagesUseCase {
  const ManageOwnerListingImagesUseCase(this._repository);

  final OwnerListingRepository _repository;

  Future<Map<String, dynamic>> add(AddOwnerListingImagesInput input) {
    return _repository.addListingImages(
      logementId: input.logementId,
      images: input.images,
    );
  }

  Future<Map<String, dynamic>> replace(ReplaceOwnerListingImageInput input) {
    return _repository.replaceListingImage(
      logementId: input.logementId,
      imageId: input.imageId,
      image: input.image,
    );
  }

  Future<Map<String, dynamic>> delete(DeleteOwnerListingImageInput input) {
    return _repository.deleteListingImage(
      logementId: input.logementId,
      imageId: input.imageId,
    );
  }
}
