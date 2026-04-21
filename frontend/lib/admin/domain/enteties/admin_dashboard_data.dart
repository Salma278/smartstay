import 'package:smartstay/views/home/property.dart';

class AdminDashboardData {
  const AdminDashboardData({
    required this.totalProperties,
    required this.totalFavorites,
    required this.totalApproved,
    required this.totalRejected,
    required this.ownerOffers,
    required this.pendingItems,
    required this.totalStudents,
    required this.averagePrice,
    required this.recentActivities,
    required this.approvalNotifications,
    required this.latestProperties,
    required this.userManagementItems,
    required this.ownerManagementItems,
  });

  final int totalProperties;
  final int totalFavorites;
  final int totalApproved;
  final int totalRejected;
  final int ownerOffers;
  final int pendingItems;
  final int totalStudents;
  final double averagePrice;
  final List<AdminActivityData> recentActivities;
  final List<AdminApprovalData> approvalNotifications;
  final List<Property> latestProperties;
  final List<AdminUserManagementData> userManagementItems;
  final List<AdminOwnerManagementData> ownerManagementItems;
}

class AdminActivityData {
  const AdminActivityData({
    required this.type,
    required this.title,
    required this.subtitle,
  });

  final String type;
  final String title;
  final String subtitle;
}

class AdminApprovalData {
  const AdminApprovalData({
    required this.title,
    required this.subtitle,
    required this.status,
  });

  final String title;
  final String subtitle;
  final String status;
}

class AdminUserManagementData {
  const AdminUserManagementData({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
  });

  final int userId;
  final String name;
  final String email;
  final String role;
  final String status;
}

class AdminOwnerManagementData {
  const AdminOwnerManagementData({
    required this.logementId,
    required this.ownerName,
    required this.propertyTitle,
    required this.city,
    required this.status,
    required this.amount,
    this.property,
  });

  final int logementId;
  final String ownerName;
  final String propertyTitle;
  final String city;
  final String status;
  final String amount;
  final Property? property;
}
