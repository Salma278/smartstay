import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class FetchColocationPostsUseCase {
  const FetchColocationPostsUseCase(this._repository);

  final ColocationRepository _repository;

  Future<List<ColocationPost>> call() {
    return _repository.fetchPosts();
  }
}
