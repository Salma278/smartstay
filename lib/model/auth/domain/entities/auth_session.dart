class AuthSession {
  const AuthSession({
    required this.token,
    required this.userId,
    required this.email,
    required this.userRole,
    this.username,
  });

  final String token;
  final int userId;
  final String email;
  final String userRole;
  final String? username;

  bool get isAdmin {
    final role = userRole.toLowerCase();
    return role == 'admin' || role == 'super_admin';
  }

  bool get isOwner => userRole.toLowerCase() == 'owner';
  bool get isStudent => userRole.toLowerCase() == 'student';

  AuthSession copyWith({
    String? token,
    int? userId,
    String? email,
    String? userRole,
    String? username,
  }) {
    return AuthSession(
      token: token ?? this.token,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      userRole: userRole ?? this.userRole,
      username: username ?? this.username,
    );
  }
}
