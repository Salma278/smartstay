import 'package:smartstay/model/colocation/domain/entities/colocation_image_attachment.dart';
import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class PublishColocationPostUseCase {
  const PublishColocationPostUseCase(this._repository);

  final ColocationRepository _repository;

  Future<void> call({
    String? wilaya,
    List<ColocationImageAttachment> images = const [],
    required String city,
    required String budget,
    required String logementType,
    required String description,
    required String gender,
    required bool smoker,
    required String lifestyle,
  }) {
    return _repository.createPost(
      wilaya: wilaya,
      images: images,
      city: city,
      budget: budget,
      logementType: logementType,
      description: description,
      gender: gender,
      smoker: smoker,
      lifestyle: lifestyle,
    );
  }
}
