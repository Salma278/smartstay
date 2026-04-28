import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class FetchRoommateChatMessagesUseCase {
  const FetchRoommateChatMessagesUseCase(this._repository);

  final ColocationRepository _repository;

  Future<List<RoommateMessage>> call(int chatId) {
    return _repository.fetchChatMessages(chatId);
  }
}
