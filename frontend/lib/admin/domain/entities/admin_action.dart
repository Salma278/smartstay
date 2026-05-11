/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Classe metier/utilitaire du module admin.
class AdminAction {
  const AdminAction({
    required this.adminName,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.timestamp,
    required this.status,
    this.reason,
  });

  final String adminName;
  final String action;
  final String targetType;
  final String targetId;
  final String timestamp;
  final String status;
  final String? reason;

  factory AdminAction.fromMap(Map<String, dynamic> map) {
    final admin = map['adminUser'] as Map<String, dynamic>? ?? const {};
    final adminName = admin['username']?.toString().trim().isNotEmpty == true
        ? admin['username'].toString()
        : (admin['email']?.toString() ?? 'admin');
    return AdminAction(
      adminName: adminName,
      action: map['action']?.toString() ?? '',
      targetType: map['targetType']?.toString() ?? '',
      targetId: map['targetId']?.toString() ?? '',
      timestamp: map['createdAt']?.toString() ?? '',
      status: map['status']?.toString() ?? 'success',
      reason: map['details'] is Map<String, dynamic>
          ? (map['details'] as Map<String, dynamic>)['reason']?.toString()
          : null,
    );
  }
}
