class ColocationPost {
  const ColocationPost({
    required this.id,
    required this.userId,
    required this.name,
    required this.wilaya,
    required this.city,
    required this.budget,
    required this.logementType,
    required this.description,
    required this.gender,
    required this.smoker,
    required this.lifestyle,
    required this.status,
    this.moderationAction = 'create',
    this.imageCount = 0,
    this.imageUrls = const [],
    this.createdAt,
  });

  final int id;
  final int userId;
  final String name;
  final String wilaya;
  final String city;
  final double budget;
  final String logementType;
  final String description;
  final String gender;
  final bool smoker;
  final String lifestyle;
  final String status;
  final String moderationAction;
  final int imageCount;
  final List<String> imageUrls;
  final DateTime? createdAt;

  bool get isActive => status == "active";
  bool get hasPendingModeration =>
      status == "pending" ||
      moderationAction == "update" ||
      moderationAction == "delete";
}

class RoommateChatPreview {
  const RoommateChatPreview({
    required this.id,
    required this.postId,
    required this.peerId,
    required this.peerName,
    required this.lastMessage,
    this.contactStatus = 'accepted',
    this.requestedByUserId,
    this.unreadCount = 0,
    this.peerProfileId,
    this.peerAvatarUrl,
    this.lastMessageAt,
    this.isBlocked = false,
    this.blockedByUserId,
    this.blockedUserId,
  });

  final int id;
  final int postId;
  final int peerId;
  final String peerName;
  final String lastMessage;
  final String contactStatus;
  final int? requestedByUserId;
  final int unreadCount;
  final int? peerProfileId;
  final String? peerAvatarUrl;
  final DateTime? lastMessageAt;
  final bool isBlocked;
  final int? blockedByUserId;
  final int? blockedUserId;
}

class RoommateMessage {
  const RoommateMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.isMine,
    this.attachmentUrl,
    this.attachmentMimeType,
    this.isRead = false,
    this.createdAt,
  });

  final int id;
  final int chatId;
  final int senderId;
  final String senderName;
  final String text;
  final bool isMine;
  final String? attachmentUrl;
  final String? attachmentMimeType;
  final bool isRead;
  final DateTime? createdAt;
}
