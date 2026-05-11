import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_image_attachment.dart';
import 'package:smartstay/model/colocation/domain/entities/colocation_models.dart';
import 'package:smartstay/model/colocation/domain/repositories/colocation_repository.dart';

class ApiColocationRepository implements ColocationRepository {
  ApiColocationRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  @override
  Future<List<ColocationPost>> fetchPosts() async {
    final response = await _authedGet('/colocation-posts');
    final data = (response['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return data.map(_mapPost).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> fetchMatches() async {
    final response = await _authedGet('/colocation/match');
    final directList = response['data'];
    if (directList is List) {
      return directList.whereType<Map<String, dynamic>>().toList();
    }
    final matchesList = response['matches'];
    if (matchesList is List) {
      return matchesList.whereType<Map<String, dynamic>>().toList();
    }
    if (response['data'] is Map<String, dynamic>) {
      final nestedMatches =
          (response['data'] as Map<String, dynamic>)['matches'];
      if (nestedMatches is List) {
        return nestedMatches.whereType<Map<String, dynamic>>().toList();
      }
    }
    return const [];
  }

  @override
  Future<List<ColocationPost>> fetchMyPosts() async {
    final response = await _authedGet('/colocation-posts/me');
    final data = (response['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return data.map(_mapPost).toList();
  }

  @override
  Future<ColocationPost> fetchPostById(int postId) async {
    final response = await _authedGet('/colocation-posts/$postId');
    final item = response['data'] as Map<String, dynamic>? ?? const {};
    if (item.isEmpty) {
      throw Exception('Publication introuvable');
    }
    return _mapPost(item);
  }

  @override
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
  }) async {
    await _authedPost('/colocation-posts', {
      'wilaya': wilaya?.trim(),
      'city': city.trim(),
      'budget': budget.trim(),
      'logementType': logementType.trim(),
      'description': description.trim(),
      'preferences': {
        'gender': gender,
        'smoker': smoker,
        'lifestyle': lifestyle,
      },
      'imagesBase64': images
          .map(
            (item) => {
              'fileName': item.fileName,
              'mimeType': item.mimeType ?? 'image/jpeg',
              'imageBase64': base64Encode(item.bytes),
            },
          )
          .toList(),
      'status': 'pending',
    });
  }

  @override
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
  }) async {
    final payload = <String, dynamic>{
      'wilaya': wilaya?.trim(),
      'city': city.trim(),
      'budget': budget.trim(),
      'logementType': logementType.trim(),
      'description': description.trim(),
      'preferences': {
        'gender': gender,
        'smoker': smoker,
        'lifestyle': lifestyle,
      },
      'status': status.trim(),
    };
    if (images != null) {
      payload['imagesBase64'] = images
          .map(
            (item) => {
              'fileName': item.fileName,
              'mimeType': item.mimeType ?? 'image/jpeg',
              'imageBase64': base64Encode(item.bytes),
            },
          )
          .toList();
    }
    await _authedPut('/colocation-posts/$postId', payload);
  }

  @override
  Future<void> deletePost(int postId) async {
    await _authedDelete('/colocation-posts/$postId');
  }

  @override
  Future<int> contactPost(int postId) async {
    final body = await _authedPost(
      '/colocation-posts/$postId/contact',
      const {},
    );
    final chat = body['data']?['chat'] as Map<String, dynamic>? ?? const {};
    return _toInt(chat['id']);
  }

  @override
  Future<int> contactUser(int userId) async {
    final body = await _authedPost(
      '/roommate-chats/contact-user/$userId',
      const {},
    );
    final chat = body['data']?['chat'] as Map<String, dynamic>? ?? const {};
    return _toInt(chat['id']);
  }

  @override
  Future<List<RoommateChatPreview>> fetchChats() async {
    final body = await _authedGet('/roommate-chats');
    final data = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return data.map((item) {
      final peer = item['peer'] as Map<String, dynamic>? ?? const {};
      return RoommateChatPreview(
        id: _toInt(item['id']),
        postId: _toInt(item['postId']),
        peerId: _toInt(peer['id']),
        peerName: peer['username']?.toString() ?? 'Étudiant',
        lastMessage: item['lastMessage']?.toString() ?? '',
        contactStatus: item['contactStatus']?.toString() ?? 'accepted',
        requestedByUserId: _toInt(item['requestedByUserId']),
        unreadCount: _toInt(item['unreadCount']),
        peerProfileId: _toInt(item['peerProfileId']),
        peerAvatarUrl: _resolveMediaUrl(item['peerAvatarUrl']),
        lastMessageAt: _parseDate(item['lastMessageAt']),
        isBlocked: item['isBlocked'] == true,
        blockedByUserId: _toNullableInt(item['blockedByUserId']),
        blockedUserId: _toNullableInt(item['blockedUserId']),
      );
    }).toList();
  }

  @override
  Future<List<RoommateMessage>> fetchChatMessages(int chatId) async {
    final body = await _authedGet('/roommate-chats/$chatId/messages');
    final data = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return data.map((item) {
      return RoommateMessage(
        id: _toInt(item['id']),
        chatId: _toInt(item['chatId']),
        senderId: _toInt(item['senderId']),
        senderName: item['senderName']?.toString() ?? 'Utilisateur',
        text: item['text']?.toString() ?? '',
        attachmentUrl: _resolveMediaUrl(item['attachmentUrl']),
        attachmentMimeType: _toNullableString(item['attachmentMimeType']),
        isMine: item['isMine'] == true,
        isRead: item['isRead'] == true,
        createdAt: _parseDate(item['createdAt']),
      );
    }).toList();
  }

  @override
  Future<RoommateMessage> sendMessage(
    int chatId,
    String text, {
    Uint8List? imageBytes,
    String? imageMimeType,
    String? imageFileName,
  }) async {
    final body = imageBytes == null
        ? await _authedPost('/roommate-chats/$chatId/messages', {
            'text': text.trim(),
          })
        : await _authedMultipart(
            '/roommate-chats/$chatId/messages',
            fields: {'text': text.trim()},
            imageBytes: imageBytes,
            imageFileName: (imageFileName ?? 'photo.jpg').trim(),
          );
    final item = body['data'] as Map<String, dynamic>? ?? const {};
    return RoommateMessage(
      id: _toInt(item['id']),
      chatId: _toInt(item['chatId']),
      senderId: _toInt(item['senderId']),
      senderName: item['senderName']?.toString() ?? 'Utilisateur',
      text: item['text']?.toString() ?? '',
      attachmentUrl: _resolveMediaUrl(item['attachmentUrl']),
      attachmentMimeType: _toNullableString(item['attachmentMimeType']),
      isMine: item['isMine'] == true,
      isRead: item['isRead'] == true,
      createdAt: _parseDate(item['createdAt']),
    );
  }

  @override
  Future<void> acceptChatRequest(int chatId, {String? message}) async {
    await _authedPut('/roommate-chats/$chatId/accept', {
      if ((message ?? '').trim().isNotEmpty) 'message': message!.trim(),
    });
  }

  @override
  Future<void> rejectChatRequest(int chatId, {String? message}) async {
    await _authedPut('/roommate-chats/$chatId/reject', {
      if ((message ?? '').trim().isNotEmpty) 'message': message!.trim(),
    });
  }

  @override
  Future<void> markAllMessagesRead(int chatId) async {
    await _authedPut('/roommate-chats/$chatId/messages/read-all', const {});
  }

  @override
  Future<int> unreadCount(int chatId) async {
    final body = await _authedGet(
      '/roommate-chats/$chatId/messages/unread-count',
    );
    return _toInt(
      (body['data'] as Map<String, dynamic>? ?? const {})['unreadCount'],
    );
  }

  @override
  Future<void> deleteChatMessage(int chatId, int messageId) async {
    await _authedDelete('/roommate-chats/$chatId/messages/$messageId');
  }

  @override
  Future<void> blockChat(int chatId) async {
    await _authedPut('/roommate-chats/$chatId/block', const {});
  }

  @override
  Future<void> unblockChat(int chatId) async {
    await _authedPut('/roommate-chats/$chatId/unblock', const {});
  }

  Future<Map<String, dynamic>> _authedGet(String path) async {
    final session = await _requireSession();
    final response = await http.get(
      Uri.parse(AppSetting.apiUrl(path)),
      headers: _headers(session.token),
    );
    return _parseAndEnsure(response);
  }

  Future<Map<String, dynamic>> _authedPost(
    String path,
    Map<String, dynamic> payload,
  ) async {
    final session = await _requireSession();
    final response = await http.post(
      Uri.parse(AppSetting.apiUrl(path)),
      headers: _headers(session.token),
      body: jsonEncode(payload),
    );
    return _parseAndEnsure(response);
  }

  Future<Map<String, dynamic>> _authedPut(
    String path,
    Map<String, dynamic> payload,
  ) async {
    final session = await _requireSession();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl(path)),
      headers: _headers(session.token),
      body: jsonEncode(payload),
    );
    return _parseAndEnsure(response);
  }

  Future<Map<String, dynamic>> _authedDelete(String path) async {
    final session = await _requireSession();
    final response = await http.delete(
      Uri.parse(AppSetting.apiUrl(path)),
      headers: _headers(session.token),
    );
    return _parseAndEnsure(response);
  }

  Future<dynamic> _requireSession() async {
    final session = await _authRepository.getSavedSession();
    if (session == null) {
      throw Exception('Session expirée. Reconnecte-toi pour continuer.');
    }
    return session;
  }

  Map<String, String> _headers(String token) => {
    ...ApiAuthInterceptor.withAuthorization(
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      token: token,
    ),
  };

  Map<String, dynamic> _parseAndEnsure(http.Response response) {
    final body = _decodeBody(response);
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/colocation',
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message =
          body['error']?.toString() ??
          body['message']?.toString() ??
          'Erreur serveur (${response.statusCode})';
      throw Exception(message);
    }
    return body;
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) return const {};
    final decoded = jsonDecode(response.body);
    if (decoded is List) {
      return {'data': decoded};
    }
    if (decoded is Map<String, dynamic>) return decoded;
    return const {};
  }

  Future<Map<String, dynamic>> _authedMultipart(
    String path, {
    required Map<String, String> fields,
    required Uint8List imageBytes,
    required String imageFileName,
  }) async {
    final session = await _requireSession();
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(AppSetting.apiUrl(path)),
    );
    request.headers.addAll(
      ApiAuthInterceptor.withAuthorization(
        headers: const {'Accept': 'application/json'},
        token: session.token,
      ),
    );
    request.fields.addAll(fields);
    request.files.add(
      http.MultipartFile.fromBytes(
        'attachment',
        imageBytes,
        filename: imageFileName,
      ),
    );
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    return _parseAndEnsure(response);
  }

  ColocationPost _mapPost(Map<String, dynamic> item) {
    Map<String, dynamic> preferences = const {};
    final rawPref = item['preferences'];
    if (rawPref is Map<String, dynamic>) {
      preferences = rawPref;
    } else if (rawPref is String && rawPref.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPref);
        if (decoded is Map<String, dynamic>) {
          preferences = decoded;
        }
      } catch (_) {}
    }

    final imageUrls = _extractPostImages(item['images']);
    final imageCount = imageUrls.length;
    return ColocationPost(
      id: _toInt(item['id']),
      userId: _toInt(item['userId']),
      name: item['name']?.toString() ?? 'Étudiant',
      wilaya: item['wilaya']?.toString() ?? '',
      city: item['city']?.toString() ?? '',
      budget: double.tryParse(item['budget']?.toString() ?? '') ?? 0,
      logementType: item['logementType']?.toString() ?? 'colocation',
      description: item['description']?.toString() ?? '',
      gender: preferences['gender']?.toString() ?? 'mixed',
      smoker: preferences['smoker'] == true,
      lifestyle: preferences['lifestyle']?.toString() ?? 'calme',
      status: item['status']?.toString() ?? 'active',
      moderationAction: item['moderationAction']?.toString() ?? 'create',
      imageCount: imageCount,
      imageUrls: imageUrls,
      createdAt: _parseDate(item['createdAt']),
    );
  }

  List<String> _extractPostImages(dynamic rawImages) {
    List<dynamic> list = const [];
    if (rawImages is List) {
      list = rawImages;
    } else if (rawImages is String && rawImages.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawImages);
        if (decoded is List) {
          list = decoded;
        }
      } catch (_) {}
    }
    final images = list.whereType<Map<String, dynamic>>().toList();
    final result = <String>[];
    for (final image in images) {
      final directUrl = _resolveMediaUrl(image['url']);
      if (directUrl != null && directUrl.isNotEmpty) {
        result.add(directUrl);
        continue;
      }
      final base64Value = image['imageBase64']?.toString().trim();
      if (base64Value != null && base64Value.isNotEmpty) {
        final mimeType = image['mimeType']?.toString().trim().isNotEmpty == true
            ? image['mimeType'].toString().trim()
            : 'image/jpeg';
        result.add('data:$mimeType;base64,$base64Value');
      }
    }
    return result;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  DateTime? _parseDate(dynamic value) {
    final raw = value?.toString();
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  int? _toNullableInt(dynamic value) {
    final parsed = _toInt(value);
    return parsed > 0 ? parsed : null;
  }

  String? _resolveMediaUrl(dynamic value) {
    final raw = value?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    return '${AppSetting.baseUrl}${raw.startsWith('/') ? '' : '/'}$raw';
  }

  String? _toNullableString(dynamic value) {
    final raw = value?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }
}
