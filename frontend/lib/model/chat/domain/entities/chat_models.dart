class ChatConversationSummary {
  const ChatConversationSummary({
    required this.id,
    required this.logementId,
    required this.displayName,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.roleLabel,
    required this.propertyTitle,
    required this.propertyPrice,
    required this.propertyLocation,
    required this.contactStatus,
    required this.otherUserId,
    this.avatarUrl,
    this.isOnline = false,
    this.lastSeenAt,
    this.hasAttachment = false,
    this.contactRequestMessage,
    this.contactResponseMessage,
    this.requestedByUserId,
    this.studentProfileId,
    this.ownerProfileId,
    this.studentUserId,
    this.ownerUserId,
    this.isRoommateChat = false,
    this.roommateChatId,
    this.isBlocked = false,
    this.blockedByUserId,
    this.blockedUserId,
  });

  final int id;
  final int logementId;
  final String displayName;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final String roleLabel;
  final String propertyTitle;
  final String propertyPrice;
  final String propertyLocation;
  final String contactStatus;
  final int otherUserId;
  final String? avatarUrl;
  final bool isOnline;
  final DateTime? lastSeenAt;
  final bool hasAttachment;
  final String? contactRequestMessage;
  final String? contactResponseMessage;
  final int? requestedByUserId;
  final int? studentProfileId;
  final int? ownerProfileId;
  final int? studentUserId;
  final int? ownerUserId;
  final bool isRoommateChat;
  final int? roommateChatId;
  final bool isBlocked;
  final int? blockedByUserId;
  final int? blockedUserId;

  bool get isPending => contactStatus == 'pending';
  bool get isAccepted => contactStatus == 'accepted';
  bool get isRejected => contactStatus == 'rejected';

  bool get isReallyOnline => isOnline;
}

class ChatMessageItem {
  const ChatMessageItem({
    required this.id,
    required this.isMine,
    required this.timeLabel,
    this.text,
    this.messageType = 'text',
    this.attachmentName,
    this.attachmentUrl,
    this.locationLat,
    this.locationLng,
    this.locationLabel,
    this.isRead = false,
  });

  final int id;
  final bool isMine;
  final String timeLabel;
  final String? text;
  final String messageType;
  final String? attachmentName;
  final String? attachmentUrl;
  final double? locationLat;
  final double? locationLng;
  final String? locationLabel;
  final bool isRead;

  bool get hasAttachment =>
      attachmentName != null && attachmentName!.trim().isNotEmpty;
}

class PublicProfileSummary {
  const PublicProfileSummary({
    required this.id,
    required this.userId,
    required this.type,
    required this.displayName,
    this.avatarUrl,
    this.bio,
    this.city,
    this.university,
    this.agencyName,
    this.budget,
    this.email,
    this.phone,
    this.address,
    this.verified = false,
  });

  final int id;
  final int userId;
  final String type;
  final String displayName;
  final String? avatarUrl;
  final String? bio;
  final String? city;
  final String? university;
  final String? agencyName;
  final num? budget;
  final String? email;
  final String? phone;
  final String? address;
  final bool verified;
}

class UserReviewSummary {
  const UserReviewSummary({
    required this.id,
    required this.rating,
    required this.authorName,
    this.authorUserId,
    this.reviewedUserId,
    this.conversationId,
    this.comment,
  });

  final int id;
  final int rating;
  final String authorName;
  final int? authorUserId;
  final int? reviewedUserId;
  final int? conversationId;
  final String? comment;
}

class UserReviewCollection {
  const UserReviewCollection({
    required this.totalReviews,
    required this.averageRating,
    required this.reviews,
  });

  final int totalReviews;
  final double? averageRating;
  final List<UserReviewSummary> reviews;
}
