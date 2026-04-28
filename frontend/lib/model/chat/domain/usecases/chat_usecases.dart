import 'dart:typed_data';

import 'package:smartstay/model/chat/data/repositories/api_chat_repository.dart';
import 'package:smartstay/model/chat/domain/entities/chat_models.dart';

class FetchConversationsUseCase {
  const FetchConversationsUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<List<ChatConversationSummary>> call() => _repository.fetchConversations();
}

class FetchConversationUseCase {
  const FetchConversationUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<ChatConversationSummary> call(int conversationId) => _repository.fetchConversation(conversationId);
}

class FetchMessagesUseCase {
  const FetchMessagesUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<List<ChatMessageItem>> call(int conversationId) => _repository.fetchMessages(conversationId);
}

class MarkAllMessagesReadUseCase {
  const MarkAllMessagesReadUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<void> call(int conversationId) => _repository.markAllMessagesRead(conversationId);
}

class SendMessageUseCase {
  const SendMessageUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<ChatMessageItem> call({required int conversationId, required String text}) => _repository.sendMessage(conversationId: conversationId, text: text);
}

class SendImageMessageUseCase {
  const SendImageMessageUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<ChatMessageItem> call({required int conversationId, required Uint8List bytes, required String fileName, String? mimeType, String? text}) =>
      _repository.sendImageMessage(conversationId: conversationId, bytes: bytes, fileName: fileName, mimeType: mimeType, text: text);
}

class AcceptContactRequestUseCase {
  const AcceptContactRequestUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<ChatConversationSummary> call({required int conversationId}) => _repository.acceptContactRequest(conversationId: conversationId);
}

class RejectContactRequestUseCase {
  const RejectContactRequestUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<ChatConversationSummary> call({required int conversationId}) => _repository.rejectContactRequest(conversationId: conversationId);
}

class BlockConversationUseCase {
  const BlockConversationUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<ChatConversationSummary> call(int conversationId) => _repository.blockConversation(conversationId);
}

class UnblockConversationUseCase {
  const UnblockConversationUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<ChatConversationSummary> call(int conversationId) => _repository.unblockConversation(conversationId);
}

class DeleteMessageUseCase {
  const DeleteMessageUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<void> call({required int conversationId, required int messageId}) => _repository.deleteMessage(conversationId: conversationId, messageId: messageId);
}

class CreateOrGetConversationUseCase {
  const CreateOrGetConversationUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<ChatConversationSummary> call({required int logementId, String? initialMessage}) =>
      _repository.createOrGetConversation(logementId: logementId, initialMessage: initialMessage);
}

class FetchPublicProfileByUserIdUseCase {
  const FetchPublicProfileByUserIdUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<PublicProfileSummary> call(int userId, {String profileType = 'student'}) =>
      _repository.fetchPublicProfileByUserId(userId, profileType: profileType);
}

class FetchUserReviewsUseCase {
  const FetchUserReviewsUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<UserReviewCollection> call(int userId) => _repository.fetchUserReviews(userId);
}

class FetchMyUserReviewUseCase {
  const FetchMyUserReviewUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<UserReviewSummary?> call({required int reviewedUserId, required int conversationId}) =>
      _repository.fetchMyUserReview(reviewedUserId: reviewedUserId, conversationId: conversationId);
}

class CreateUserReviewUseCase {
  const CreateUserReviewUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<void> call({required int reviewedUserId, required int conversationId, required int rating, String? comment}) =>
      _repository.createUserReview(reviewedUserId: reviewedUserId, conversationId: conversationId, rating: rating, comment: comment);
}

class UpdateUserReviewUseCase {
  const UpdateUserReviewUseCase(this._repository);
  final ApiChatRepository _repository;
  Future<void> call({required int reviewId, required int rating, String? comment}) =>
      _repository.updateReview(reviewId: reviewId, rating: rating, comment: comment);
}
