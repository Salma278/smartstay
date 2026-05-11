class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.dataRefId,
    this.dataRefType,
  });

  final int id;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final DateTime? createdAt;
  final int? dataRefId;
  final String? dataRefType;

  factory NotificationItem.fromMap(Map<String, dynamic> map) {
    final idValue = map['id'];
    final id = idValue is int ? idValue : int.tryParse('$idValue') ?? 0;
    final createdAtRaw = map['createdAt']?.toString();
    return NotificationItem(
      id: id,
      title: map['title']?.toString() ?? 'Notification',
      message: map['message']?.toString() ?? '',
      type: map['type']?.toString() ?? '',
      isRead: map['isRead'] == true,
      createdAt: createdAtRaw == null ? null : DateTime.tryParse(createdAtRaw),
      dataRefId: int.tryParse(map['dataRefId']?.toString() ?? ''),
      dataRefType: map['dataRefType']?.toString(),
    );
  }
}
