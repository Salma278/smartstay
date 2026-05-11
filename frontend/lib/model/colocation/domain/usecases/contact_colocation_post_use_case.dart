import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class ContactColocationPostUseCase {
  const ContactColocationPostUseCase(this._repository);

  final ColocationRepository _repository;

  Future<int> call(int postId) {
    return _repository.contactPost(postId);
  }
}

class ContactRoommateByUserIdUseCase {
  const ContactRoommateByUserIdUseCase(this._repository);

  final ColocationRepository _repository;

  Future<int> call(int userId) {
    return _repository.contactUser(userId);
  }
}
