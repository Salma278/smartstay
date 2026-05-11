import 'dart:typed_data';

import 'package:smartstay/model/colocation/domain/entities/colocation_image_attachment.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';

abstract class ColocationRepository {
  Future<List<ColocationPost>> fetchPosts();
  Future<List<Map<String, dynamic>>> fetchMatches();
  Future<List<ColocationPost>> fetchMyPosts();
  Future<ColocationPost> fetchPostById(int postId);

  Future<void> createPost({
    String? wilaya,
    List<ColocationImageAttachment> images = const [],
    required String city,
    required String budget,
    required String logementType,
    required String description,
    required String gender,
    required bool smoker,
    required String lifestyle,
  });

  Future<void> updatePost(
    int postId, {
    List<ColocationImageAttachment>? images,
    String? wilaya,
    required String city,
    required String budget,
    required String logementType,
    required String description,
    required String gender,
    required bool smoker,
    required String lifestyle,
    required String status,
  });

  Future<void> deletePost(int postId);
  Future<int> contactPost(int postId);
  Future<int> contactUser(int userId);
  Future<List<RoommateChatPreview>> fetchChats();
  Future<List<RoommateMessage>> fetchChatMessages(int chatId);
  Future<RoommateMessage> sendMessage(
    int chatId,
    String text, {
    Uint8List? imageBytes,
    String? imageMimeType,
    String? imageFileName,
  });
  Future<void> acceptChatRequest(int chatId, {String? message});
  Future<void> rejectChatRequest(int chatId, {String? message});
  Future<void> markAllMessagesRead(int chatId);
  Future<int> unreadCount(int chatId);
  Future<void> deleteChatMessage(int chatId, int messageId);
  Future<void> blockChat(int chatId);
  Future<void> unblockChat(int chatId);
}
