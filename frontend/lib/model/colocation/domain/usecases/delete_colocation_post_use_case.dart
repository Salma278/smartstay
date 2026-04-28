import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class DeleteColocationPostUseCase {
  const DeleteColocationPostUseCase(this._repository);

  final ColocationRepository _repository;

  Future<void> call(int postId) {
    return _repository.deletePost(postId);
  }
}
