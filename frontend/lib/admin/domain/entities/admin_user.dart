/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Classe metier/utilitaire du module admin.
class AdminUser {
  const AdminUser({
    required this.id,
    required this.username,
    required this.email,
    required this.userRole,
    required this.adminRole,
    required this.adminZone,
    required this.adminStatus,
    required this.blocked,
    this.lastAdminActivityAt,
  });

  final int id;
  final String username;
  final String email;
  final String userRole;
  final String adminRole;
  final String adminZone;
  final String adminStatus;
  final bool blocked;
  final String? lastAdminActivityAt;

  factory AdminUser.fromMap(Map<String, dynamic> map) {
    return AdminUser(
      id: map['id'] is int
          ? map['id'] as int
          : int.tryParse('${map['id']}') ?? 0,
      username: map['username']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      userRole: map['user_role']?.toString() ?? 'admin',
      adminRole: map['admin_role']?.toString() ?? 'admin',
      adminZone: map['admin_zone']?.toString() ?? '',
      adminStatus: map['admin_status']?.toString() ?? 'active',
      blocked: map['blocked'] == true,
      lastAdminActivityAt: map['last_admin_activity_at']?.toString(),
    );
  }
}
