import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_image_attachment.dart';

class UpdateColocationPostUseCase {
  const UpdateColocationPostUseCase(this._repository);

  final ColocationRepository _repository;

  Future<void> call(
    int postId, {
    List<ColocationImageAttachment>? images,
    String? wilaya,
    required String city,
    required String budget,
    required String logementType,
    required String description,
    required String gender,
    required bool smoker,
    required String lifestyle,
    required String status,
  }) {
    return _repository.updatePost(
      postId,
      images: images,
      wilaya: wilaya,
      city: city,
      budget: budget,
      logementType: logementType,
      description: description,
      gender: gender,
      smoker: smoker,
      lifestyle: lifestyle,
      status: status,
    );
  }
}
