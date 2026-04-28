import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class FetchRoommateChatsUseCase {
  const FetchRoommateChatsUseCase(this._repository);

  final ColocationRepository _repository;

  Future<List<RoommateChatPreview>> call() {
    return _repository.fetchChats();
  }
}
