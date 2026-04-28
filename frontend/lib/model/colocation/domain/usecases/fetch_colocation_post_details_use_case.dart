import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class FetchColocationPostDetailsUseCase {
  const FetchColocationPostDetailsUseCase(this._repository);

  final ColocationRepository _repository;

  Future<ColocationPost> call(int postId) {
    return _repository.fetchPostById(postId);
  }
}
