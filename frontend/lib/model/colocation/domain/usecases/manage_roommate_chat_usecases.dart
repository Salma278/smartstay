import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class AcceptRoommateChatRequestUseCase {
  const AcceptRoommateChatRequestUseCase(this._repository);
  final ColocationRepository _repository;
  Future<void> call(int chatId, {String? message}) =>
      _repository.acceptChatRequest(chatId, message: message);
}

class RejectRoommateChatRequestUseCase {
  const RejectRoommateChatRequestUseCase(this._repository);
  final ColocationRepository _repository;
  Future<void> call(int chatId, {String? message}) =>
      _repository.rejectChatRequest(chatId, message: message);
}

class MarkRoommateMessagesReadUseCase {
  const MarkRoommateMessagesReadUseCase(this._repository);
  final ColocationRepository _repository;
  Future<void> call(int chatId) => _repository.markAllMessagesRead(chatId);
}

class DeleteRoommateChatMessageUseCase {
  const DeleteRoommateChatMessageUseCase(this._repository);
  final ColocationRepository _repository;
  Future<void> call(int chatId, int messageId) =>
      _repository.deleteChatMessage(chatId, messageId);
}

class BlockRoommateChatUseCase {
  const BlockRoommateChatUseCase(this._repository);
  final ColocationRepository _repository;
  Future<void> call(int chatId) => _repository.blockChat(chatId);
}

class UnblockRoommateChatUseCase {
  const UnblockRoommateChatUseCase(this._repository);
  final ColocationRepository _repository;
  Future<void> call(int chatId) => _repository.unblockChat(chatId);
}
