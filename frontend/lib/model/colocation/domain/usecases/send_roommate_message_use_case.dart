import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class SendRoommateMessageUseCase {
  const SendRoommateMessageUseCase(this._repository);

  final ColocationRepository _repository;

  Future<RoommateMessage> call(int chatId, String text) {
    return _repository.sendMessage(chatId, text);
  }
}
