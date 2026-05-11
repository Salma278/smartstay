import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';

import 'package:smartstay/model/chat/domain/entities/chat_models.dart';

class ApiChatRepository {
  ApiChatRepository({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<List<ChatConversationSummary>> fetchConversations() async {
    final session = await _requireSession();

    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/conversations?pageSize=100')),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final items = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final conversations = items
        .map((item) => _mapConversation(item, session))
        .toList();

    final enriched = await Future.wait(
      conversations.map((conversation) async {
        final unreadCount = await _fetchUnreadCount(
          session: session,
          conversationId: conversation.id,
        );
        return ChatConversationSummary(
          id: conversation.id,
          logementId: conversation.logementId,
          displayName: conversation.displayName,
          lastMessage: conversation.lastMessage,
          lastMessageAt: conversation.lastMessageAt,
          unreadCount: unreadCount,
          roleLabel: conversation.roleLabel,
          propertyTitle: conversation.propertyTitle,
          propertyPrice: conversation.propertyPrice,
          propertyLocation: conversation.propertyLocation,
          contactStatus: conversation.contactStatus,
          otherUserId: conversation.otherUserId,
          avatarUrl: conversation.avatarUrl,
          isOnline: conversation.isOnline,
          lastSeenAt: conversation.lastSeenAt,
          hasAttachment: conversation.hasAttachment,
          contactRequestMessage: conversation.contactRequestMessage,
          contactResponseMessage: conversation.contactResponseMessage,
          requestedByUserId: conversation.requestedByUserId,
          studentProfileId: conversation.studentProfileId,
          ownerProfileId: conversation.ownerProfileId,
          studentUserId: conversation.studentUserId,
          ownerUserId: conversation.ownerUserId,
          isBlocked: conversation.isBlocked,
          blockedByUserId: conversation.blockedByUserId,
          blockedUserId: conversation.blockedUserId,
        );
      }),
    );

    return enriched;
  }

  Future<List<ChatMessageItem>> fetchMessages(int conversationId) async {
    final session = await _requireSession();

    final response = await http.get(
      Uri.parse(
        AppSetting.apiUrl(
          '/conversations/$conversationId/messages?pageSize=100&sortOrder=asc',
        ),
      ),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final items = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return items.map((item) => _mapMessage(item, session)).toList();
  }

  Future<ChatMessageItem> sendMessage({
    required int conversationId,
    required String text,
  }) async {
    final session = await _requireSession();

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/conversations/$conversationId/messages')),
      headers: _headers(session.token),
      body: jsonEncode({'text': text.trim()}),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final item = body['data'] as Map<String, dynamic>? ?? const {};
    return _mapMessage(item, session);
  }

  Future<ChatMessageItem> sendImageMessage({
    required int conversationId,
    required Uint8List bytes,
    required String fileName,
    String? mimeType,
    String? text,
  }) async {
    final session = await _requireSession();
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(AppSetting.apiUrl('/conversations/$conversationId/messages')),
    );

    request.headers['Authorization'] = 'Bearer ${session.token}';
    request.headers['Accept'] = 'application/json';
    if ((text ?? '').trim().isNotEmpty) {
      request.fields['text'] = text!.trim();
    }

    request.files.add(
      http.MultipartFile.fromBytes('attachment', bytes, filename: fileName),
    );

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final item = body['data'] as Map<String, dynamic>? ?? const {};
    return _mapMessage(item, session);
  }

  Future<ChatConversationSummary> createOrGetConversation({
    required int logementId,
    String? initialMessage,
  }) async {
    final session = await _requireSession();

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/conversations')),
      headers: _headers(session.token),
      body: jsonEncode({
        'logementId': logementId,
        'initialMessage': initialMessage?.trim(),
      }),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final item = body['data'] as Map<String, dynamic>? ?? const {};
    final conversation = _mapConversation(item, session);
    final unreadCount = await _fetchUnreadCount(
      session: session,
      conversationId: conversation.id,
    );

    return ChatConversationSummary(
      id: conversation.id,
      logementId: conversation.logementId,
      displayName: conversation.displayName,
      lastMessage: conversation.lastMessage,
      lastMessageAt: conversation.lastMessageAt,
      unreadCount: unreadCount,
      roleLabel: conversation.roleLabel,
      propertyTitle: conversation.propertyTitle,
      propertyPrice: conversation.propertyPrice,
      propertyLocation: conversation.propertyLocation,
      contactStatus: conversation.contactStatus,
      otherUserId: conversation.otherUserId,
      avatarUrl: conversation.avatarUrl,
      isOnline: conversation.isOnline,
      lastSeenAt: conversation.lastSeenAt,
      hasAttachment: conversation.hasAttachment,
      contactRequestMessage: conversation.contactRequestMessage,
      contactResponseMessage: conversation.contactResponseMessage,
      requestedByUserId: conversation.requestedByUserId,
      studentProfileId: conversation.studentProfileId,
      ownerProfileId: conversation.ownerProfileId,
      studentUserId: conversation.studentUserId,
      ownerUserId: conversation.ownerUserId,
      isBlocked: conversation.isBlocked,
      blockedByUserId: conversation.blockedByUserId,
      blockedUserId: conversation.blockedUserId,
    );
  }

  Future<ChatConversationSummary> fetchConversation(int conversationId) async {
    final session = await _requireSession();

    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/conversations/$conversationId')),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    final item = body['data'] as Map<String, dynamic>? ?? const {};
    final conversation = _mapConversation(item, session);
    final unreadCount = await _fetchUnreadCount(
      session: session,
      conversationId: conversation.id,
    );

    return ChatConversationSummary(
      id: conversation.id,
      logementId: conversation.logementId,
      displayName: conversation.displayName,
      lastMessage: conversation.lastMessage,
      lastMessageAt: conversation.lastMessageAt,
      unreadCount: unreadCount,
      roleLabel: conversation.roleLabel,
      propertyTitle: conversation.propertyTitle,
      propertyPrice: conversation.propertyPrice,
      propertyLocation: conversation.propertyLocation,
      contactStatus: conversation.contactStatus,
      otherUserId: conversation.otherUserId,
      avatarUrl: conversation.avatarUrl,
      isOnline: conversation.isOnline,
      lastSeenAt: conversation.lastSeenAt,
      hasAttachment: conversation.hasAttachment,
      contactRequestMessage: conversation.contactRequestMessage,
      contactResponseMessage: conversation.contactResponseMessage,
      requestedByUserId: conversation.requestedByUserId,
      studentProfileId: conversation.studentProfileId,
      ownerProfileId: conversation.ownerProfileId,
      studentUserId: conversation.studentUserId,
      ownerUserId: conversation.ownerUserId,
      isBlocked: conversation.isBlocked,
      blockedByUserId: conversation.blockedByUserId,
      blockedUserId: conversation.blockedUserId,
    );
  }

  Future<ChatConversationSummary> acceptContactRequest({
    required int conversationId,
    String? message,
  }) async {
    return _respondToContactRequest(
      conversationId: conversationId,
      pathSuffix: 'accept',
      message: message,
    );
  }

  Future<ChatConversationSummary> rejectContactRequest({
    required int conversationId,
    String? message,
  }) async {
    return _respondToContactRequest(
      conversationId: conversationId,
      pathSuffix: 'reject',
      message: message,
    );
  }

  Future<PublicProfileSummary> fetchPublicProfile(
    int profileId, {
    String? profileType,
  }) async {
    final uri = Uri.parse(AppSetting.apiUrl('/profile/$profileId')).replace(
      queryParameters: {
        if ((profileType ?? '').trim().isNotEmpty) 'type': profileType!.trim(),
      },
    );

    final response = await http.get(
      uri,
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? body;
    final user = _asMap(data['user']);
    return PublicProfileSummary(
      id: _parseId(data['id']),
      userId: _parseId(user['id']),
      type: data['type']?.toString() ?? 'user',
      displayName: data['fullName']?.toString().trim().isNotEmpty == true
          ? data['fullName'].toString()
          : data['agencyName']?.toString() ??
                user['username']?.toString() ??
                'Utilisateur',
      avatarUrl: _resolveMediaUrl(data['avatar']),
      bio: data['bio']?.toString(),
      city: data['city']?.toString(),
      university: data['university']?.toString(),
      agencyName: data['agencyName']?.toString(),
      budget: _parseNullableInt(data['budget']) ?? _parseNum(data['budget']),
      email: data['email']?.toString() ?? user['email']?.toString(),
      phone: data['phone']?.toString(),
      address: data['address']?.toString(),
      verified: data['verified'] == true,
    );
  }

  Future<PublicProfileSummary> fetchPublicProfileByUserId(
    int userId, {
    String? profileType,
  }) async {
    final uri = Uri.parse(AppSetting.apiUrl('/profile/user/$userId')).replace(
      queryParameters: {
        if ((profileType ?? '').trim().isNotEmpty) 'type': profileType!.trim(),
      },
    );

    final response = await http.get(
      uri,
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? body;
    final user = _asMap(data['user']);
    return PublicProfileSummary(
      id: _parseId(data['id']),
      userId: _parseId(user['id']),
      type: data['type']?.toString() ?? 'user',
      displayName: data['fullName']?.toString().trim().isNotEmpty == true
          ? data['fullName'].toString()
          : data['agencyName']?.toString() ??
                user['username']?.toString() ??
                'Utilisateur',
      avatarUrl: _resolveMediaUrl(data['avatar']),
      bio: data['bio']?.toString(),
      city: data['city']?.toString(),
      university: data['university']?.toString(),
      agencyName: data['agencyName']?.toString(),
      budget: _parseNullableInt(data['budget']) ?? _parseNum(data['budget']),
      email: data['email']?.toString() ?? user['email']?.toString(),
      phone: data['phone']?.toString(),
      address: data['address']?.toString(),
      verified: data['verified'] == true,
    );
  }

  Future<UserReviewCollection> fetchUserReviews(int userId) async {
    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/reviews/user/$userId')),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final items = (data['reviews'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return UserReviewCollection(
      totalReviews: _parseId(data['totalReviews']),
      averageRating: _parseDouble(data['averageRating']),
      reviews: items.map(_mapUserReview).toList(),
    );
  }

  Future<void> createUserReview({
    required int reviewedUserId,
    required int conversationId,
    required int rating,
    String? comment,
  }) async {
    final session = await _requireSession();

    final response = await http.post(
      Uri.parse(AppSetting.apiUrl('/reviews')),
      headers: _headers(session.token),
      body: jsonEncode({
        'reviewType': 'user',
        'reviewedUserId': reviewedUserId,
        if (conversationId > 0) 'conversationId': conversationId,
        'rating': rating,
        'comment': comment?.trim(),
      }),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> updateReview({
    required int reviewId,
    required int rating,
    String? comment,
  }) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/reviews/$reviewId')),
      headers: _headers(session.token),
      body: jsonEncode({'rating': rating, 'comment': comment?.trim()}),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<UserReviewSummary?> fetchMyUserReview({
    required int reviewedUserId,
    required int conversationId,
  }) async {
    final session = await _requireSession();

    final response = await http.get(
      Uri.parse(AppSetting.apiUrl('/reviews/my-reviews')),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final items = (data['reviews'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();

    for (final item in items) {
      final review = _mapUserReview(item);
      final isSameReviewedUser = review.reviewedUserId == reviewedUserId;
      final isSameConversation =
          conversationId > 0 ? review.conversationId == conversationId : true;
      if (isSameReviewedUser && isSameConversation) {
        return review;
      }
    }

    return null;
  }

  Future<void> markAllMessagesRead(int conversationId) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(
        AppSetting.apiUrl('/conversations/$conversationId/messages/read-all'),
      ),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> deleteMessage({
    required int conversationId,
    required int messageId,
  }) async {
    final session = await _requireSession();

    final response = await http.delete(
      Uri.parse(
        AppSetting.apiUrl('/conversations/$conversationId/messages/$messageId'),
      ),
      headers: _headers(session.token),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<ChatConversationSummary> blockConversation(int conversationId) async {
    return _toggleBlock(conversationId: conversationId, action: 'block');
  }

  Future<ChatConversationSummary> unblockConversation(int conversationId) async {
    return _toggleBlock(conversationId: conversationId, action: 'unblock');
  }

  Future<int> _fetchUnreadCount({
    required AuthSession session,
    required int conversationId,
  }) async {
    try {
      final response = await http.get(
        Uri.parse(
          AppSetting.apiUrl(
            '/conversations/$conversationId/messages/unread-count',
          ),
        ),
        headers: _headers(session.token),
      );

      final body = _decodeBody(response);
      _ensureSuccess(response, body);

      final data = body['data'] as Map<String, dynamic>? ?? const {};
      return _parseId(data['unreadCount']);
    } catch (_) {
      return 0;
    }
  }

  Future<ChatConversationSummary> _respondToContactRequest({
    required int conversationId,
    required String pathSuffix,
    String? message,
  }) async {
    final session = await _requireSession();

    final response = await http.put(
      Uri.parse(
        AppSetting.apiUrl('/conversations/$conversationId/$pathSuffix'),
      ),
      headers: _headers(session.token),
      body: jsonEncode({'message': message?.trim()}),
    );

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final item = body['data'] as Map<String, dynamic>? ?? const {};
    return _mapConversation(item, session);
  }

  Future<ChatConversationSummary> _toggleBlock({
    required int conversationId,
    required String action,
  }) async {
    final session = await _requireSession();
    final response = await http.put(
      Uri.parse(AppSetting.apiUrl('/conversations/$conversationId/$action')),
      headers: _headers(session.token),
      body: jsonEncode(const {}),
    );
    final body = _decodeBody(response);
    _ensureSuccess(response, body);
    final item = body['data'] as Map<String, dynamic>? ?? const {};
    return _mapConversation(item, session);
  }

  Future<AuthSession> _requireSession() async {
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

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) {
      return const {};
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return const {};
  }

  void _ensureSuccess(http.Response response, Map<String, dynamic> body) {
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      authRepository: _authRepository,
      requestedRoute: '/NavigatorScreen',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    final error = body['error'];
    final message = error is Map<String, dynamic>
        ? error['message']?.toString()
        : error?.toString();

    throw Exception(
      message ??
          body['message']?.toString() ??
          'Erreur serveur (${response.statusCode})',
    );
  }

  ChatConversationSummary _mapConversation(
    Map<String, dynamic> item,
    AuthSession session,
  ) {
    final student = _asMap(item['student']);
    final owner = _asMap(item['owner']);
    final logement = _asMap(item['logement']);
    final currentUserId = session.userId;
    final ownerUserId = _parseId(item['ownerUserId'] ?? owner['id']);
    final studentUserId = _parseId(item['studentUserId'] ?? student['id']);
    final isCurrentUserStudent = currentUserId == studentUserId;

    final otherUser = isCurrentUserStudent ? owner : student;
    final roleLabel = isCurrentUserStudent ? 'Owner' : 'Student';
    final otherUserId = isCurrentUserStudent ? ownerUserId : studentUserId;
    final isOnline = isCurrentUserStudent
        ? item['ownerIsOnline'] == true
        : item['studentIsOnline'] == true;
    final lastSeenAt =
        _parseDate(
          isCurrentUserStudent
              ? item['ownerLastSeenAt']
              : item['studentLastSeenAt'],
        ) ??
        _parseDate(
          isCurrentUserStudent
              ? item['ownerLastHeartbeatAt']
              : item['studentLastHeartbeatAt'],
        );

    final price =
        _parseNullableInt(logement['prix']) ??
        _parseNullableInt(logement['price']);

    return ChatConversationSummary(
      id: _parseId(item['id']),
      logementId: _parseId(logement['id']),
      displayName: _displayName(
        otherUser,
        preferredName: currentUserId == studentUserId
            ? item['ownerDisplayName']?.toString()
            : item['studentDisplayName']?.toString(),
      ),
      lastMessage: item['lastMessage']?.toString().trim().isNotEmpty == true
          ? item['lastMessage'].toString()
          : 'Commencez la conversation',
      lastMessageAt: _parseDate(item['lastMessageAt'] ?? item['updatedAt']),
      unreadCount: 0,
      roleLabel: roleLabel,
      propertyTitle:
          logement['title']?.toString() ??
          logement['nom']?.toString() ??
          'Logement SmartStay',
      propertyPrice: price != null ? '$price dt / month' : 'Prix indisponible',
      propertyLocation: logement['city']?.toString().trim().isNotEmpty == true
          ? logement['city'].toString()
          : logement['location']?.toString() ??
                logement['adresse']?.toString() ??
                'Localisation indisponible',
      contactStatus: item['contactStatus']?.toString() ?? 'accepted',
      otherUserId: otherUserId,
      avatarUrl: _resolveMediaUrl(
        currentUserId == studentUserId
            ? item['ownerAvatarUrl']
            : item['studentAvatarUrl'],
      ),
      isOnline: isOnline,
      lastSeenAt: lastSeenAt,
      hasAttachment: item['lastMessage']?.toString() == 'Pièce jointe',
      contactRequestMessage: item['contactRequestMessage']?.toString(),
      contactResponseMessage: item['contactResponseMessage']?.toString(),
      requestedByUserId: _parseNullableInt(item['requestedByUserId']),
      studentProfileId: _parseNullableInt(item['studentProfileId']),
      ownerProfileId: _parseNullableInt(item['ownerProfileId']),
      studentUserId: studentUserId == 0 ? null : studentUserId,
      ownerUserId: ownerUserId == 0 ? null : ownerUserId,
      isBlocked: item['isBlocked'] == true,
      blockedByUserId: _parseNullableInt(item['blockedByUserId']),
      blockedUserId: _parseNullableInt(item['blockedUserId']),
    );
  }

  ChatMessageItem _mapMessage(Map<String, dynamic> item, AuthSession session) {
    final attachment = _asMap(item['attachment']);
    final attachmentUrl = _resolveMediaUrl(attachment['url']);

    return ChatMessageItem(
      id: _parseId(item['id']),
      isMine: _parseId(_asMap(item['sender'])['id']) == session.userId,
      text: item['text']?.toString(),
      messageType: item['messageType']?.toString().trim().isNotEmpty == true
          ? item['messageType'].toString()
          : 'text',
      timeLabel: _formatMessageTime(_parseDate(item['createdAt'])),
      attachmentName: attachment['name']?.toString().trim().isNotEmpty == true
          ? attachment['name'].toString()
          : null,
      attachmentUrl: attachmentUrl,
      locationLat: _parseDouble(item['locationLat']),
      locationLng: _parseDouble(item['locationLng']),
      locationLabel: item['locationLabel']?.toString(),
      isRead: item['isRead'] == true,
    );
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    return const {};
  }

  int _parseId(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  int? _parseNullableInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '');
  }

  num? _parseNum(dynamic value) {
    if (value is num) {
      return value;
    }
    return num.tryParse(value?.toString() ?? '');
  }

  double? _parseDouble(dynamic value) {
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '');
  }

  DateTime? _parseDate(dynamic value) {
    final text = value?.toString();
    if (text == null || text.isEmpty) {
      return null;
    }
    return DateTime.tryParse(text);
  }

  String _displayName(Map<String, dynamic> user, {String? preferredName}) {
    final preferred = preferredName?.trim();
    if (preferred != null && preferred.isNotEmpty) {
      return preferred;
    }

    final username = user['username']?.toString().trim();
    if (username != null && username.isNotEmpty) {
      return username;
    }

    final email = user['email']?.toString().trim();
    if (email != null && email.isNotEmpty) {
      return email;
    }

    return 'Utilisateur SmartStay';
  }

  String _formatMessageTime(DateTime? date) {
    if (date == null) {
      return '';
    }

    final local = date.toLocal();
    final now = DateTime.now();
    final sameDay =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;

    if (sameDay) {
      final hour = local.hour.toString().padLeft(2, '0');
      final minute = local.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    }

    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday =
        local.year == yesterday.year &&
        local.month == yesterday.month &&
        local.day == yesterday.day;

    if (isYesterday) {
      return 'Hier';
    }

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month';
  }

  String? _resolveMediaUrl(dynamic value) {
    final raw = value?.toString().trim();
    if (raw == null || raw.isEmpty) {
      return null;
    }

    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }

    return '${AppSetting.baseUrl}$raw';
  }

  UserReviewSummary _mapUserReview(Map<String, dynamic> item) {
    final author = _asMap(item['users_permissions_user']);
    final reviewedUser = _asMap(item['reviewedUser']);
    final conversation = _asMap(item['conversation']);
    return UserReviewSummary(
      id: _parseId(item['id']),
      rating: _parseId(item['rating']),
      authorName:
          author['username']?.toString() ??
          author['email']?.toString() ??
          'Utilisateur',
      authorUserId: _parseNullableInt(author['id']),
      reviewedUserId: _parseNullableInt(
        reviewedUser['id'] ?? item['reviewedUser'],
      ),
      conversationId: _parseNullableInt(
        conversation['id'] ?? item['conversation'],
      ),
      comment: item['comment']?.toString(),
    );
  }
}
