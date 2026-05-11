/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Classe metier/utilitaire du module admin.
class AdminDashboardData {
  const AdminDashboardData({
    this.accessProfile = const AdminAccessProfile(),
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
    this.kpiTrends = const AdminKpiTrends(),
    this.evolution = const AdminEvolutionData(),
    this.approvalInsight = const AdminApprovalInsightData(),
    this.actionRequired = const AdminActionRequiredData(),
    this.rejectionAnalysis = const [],
    this.zoneStats = const [],
    this.smartInsights = const [],
    this.smartInsight = 'Aucune donnée analytique disponible pour le moment.',
  });

  final AdminAccessProfile accessProfile;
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
  final List<AdminPropertyData> latestProperties;
  final List<AdminUserManagementData> userManagementItems;
  final List<AdminOwnerManagementData> ownerManagementItems;
  final AdminKpiTrends kpiTrends;
  final AdminEvolutionData evolution;
  final AdminApprovalInsightData approvalInsight;
  final AdminActionRequiredData actionRequired;
  final List<AdminRejectionReasonData> rejectionAnalysis;
  final List<AdminZoneStatData> zoneStats;
  final List<AdminSmartInsightData> smartInsights;
  final String smartInsight;
}

// Classe metier/utilitaire du module admin.
class AdminKpiTrends {
  const AdminKpiTrends({
    this.usersDeltaWeek = 0,
    this.studentsDeltaWeek = 0,
    this.propsDeltaWeek = 0,
    this.pendingDeltaToday = 0,
    this.approvedDeltaWeek = 0,
    this.rejectedDeltaWeek = 0,
  });

  final int usersDeltaWeek;
  final int studentsDeltaWeek;
  final int propsDeltaWeek;
  final int pendingDeltaToday;
  final int approvedDeltaWeek;
  final int rejectedDeltaWeek;
}

// Classe metier/utilitaire du module admin.
class AdminEvolutionData {
  const AdminEvolutionData({
    this.usersGrowthPercent = 0,
    this.usersWeekCount = 0,
    this.usersPreviousWeekCount = 0,
    this.logementsAddedWeek = 0,
    this.approvedWeek = 0,
    this.rejectedWeek = 0,
    this.dayLabels = const [],
    this.dayTimestamps = const [],
    this.usersDaily = const [],
    this.logementsDaily = const [],
    this.approvedDaily = const [],
    this.rejectedDaily = const [],
  });

  final int usersGrowthPercent;
  final int usersWeekCount;
  final int usersPreviousWeekCount;
  final int logementsAddedWeek;
  final int approvedWeek;
  final int rejectedWeek;
  final List<String> dayLabels;
  final List<String> dayTimestamps;
  final List<int> usersDaily;
  final List<int> logementsDaily;
  final List<int> approvedDaily;
  final List<int> rejectedDaily;
}

// Classe metier/utilitaire du module admin.
class AdminApprovalInsightData {
  const AdminApprovalInsightData({
    this.currentRatePercent = 0,
    this.lastWeekRatePercent = 0,
    this.rejectionRatePercent = 0,
  });

  final int currentRatePercent;
  final int lastWeekRatePercent;
  final int rejectionRatePercent;
}

// Classe metier/utilitaire du module admin.
class AdminActionRequiredData {
  const AdminActionRequiredData({
    this.pendingLogements = 0,
    this.urgentActions = 0,
  });

  final int pendingLogements;
  final int urgentActions;
}

// Classe metier/utilitaire du module admin.
class AdminRejectionReasonData {
  const AdminRejectionReasonData({
    required this.reason,
    required this.count,
    required this.percent,
  });

  final String reason;
  final int count;
  final int percent;
}

// Classe metier/utilitaire du module admin.
class AdminZoneStatData {
  const AdminZoneStatData({
    required this.zone,
    required this.activeLogements,
    required this.pendingLogements,
    required this.rejectedLogements,
  });

  final String zone;
  final int activeLogements;
  final int pendingLogements;
  final int rejectedLogements;
}

// Classe metier/utilitaire du module admin.
class AdminSmartInsightData {
  const AdminSmartInsightData({
    required this.type,
    required this.message,
    this.recommendation,
  });

  final String type;
  final String message;
  final String? recommendation;
}

// Classe metier/utilitaire du module admin.
class AdminPropertyData {
  const AdminPropertyData({
    required this.id,
    required this.logementId,
    required this.nom,
    required this.type,
    required this.lieu,
    required this.prix,
    required this.note,
    required this.imageUrl,
    this.imageUrls = const [],
    required this.description,
    required this.distance,
    required this.facilities,
    this.favorite = false,
    this.favoriteId,
    this.ownerId,
    this.address,
    this.availableNow = false,
    this.availableFrom,
    this.availableTo,
    this.rules = const [],
    this.latitude,
    this.longitude,
    this.rooms,
    this.campusDistanceKm,
    this.roommateCount,
    this.preferredGender = 'any',
    this.smokingAllowed = false,
    this.petsAllowed = false,
    this.amenities = const [],
    this.reviewCount = 0,
  });

  final String id;
  final int logementId;
  final String nom;
  final String type;
  final String lieu;
  final int prix;
  final double note;
  final String imageUrl;
  final List<String> imageUrls;
  final String description;
  final String distance;
  final List<String> facilities;
  final List<String> rules;
  final bool favorite;
  final int? favoriteId;
  final int? ownerId;
  final String? address;
  final bool availableNow;
  final String? availableFrom;
  final String? availableTo;
  final double? latitude;
  final double? longitude;
  final int? rooms;
  final double? campusDistanceKm;
  final int? roommateCount;
  final String preferredGender;
  final bool smokingAllowed;
  final bool petsAllowed;
  final List<String> amenities;
  final int reviewCount;
}

// Classe metier/utilitaire du module admin.
class AdminActivityData {
  const AdminActivityData({
    required this.type,
    required this.title,
    required this.subtitle,
    this.createdAt,
  });

  final String type;
  final String title;
  final String subtitle;
  final String? createdAt;
}

// Classe metier/utilitaire du module admin.
class AdminApprovalData {
  const AdminApprovalData({
    required this.title,
    required this.subtitle,
    required this.status,
    this.target = 'logement',
  });

  final String title;
  final String subtitle;
  final String status;
  final String target;
}

// Classe metier/utilitaire du module admin.
class AdminUserManagementData {
  const AdminUserManagementData({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.zone,
    this.lastActivityAt,
  });

  final int userId;
  final String name;
  final String email;
  final String role;
  final String status;
  final String? zone;
  final String? lastActivityAt;
}

// Classe metier/utilitaire du module admin.
class AdminAccessProfile {
  const AdminAccessProfile({
    this.userId = 0,
    this.email = '',
    this.username,
    this.userRole = 'admin',
    this.adminRole = 'admin',
    this.adminZone,
    this.adminStatus = 'active',
  });

  final int userId;
  final String email;
  final String? username;
  final String userRole;
  final String adminRole;
  final String? adminZone;
  final String adminStatus;

  bool get isSuperAdmin =>
      adminRole.toLowerCase() == 'super_admin' ||
      userRole.toLowerCase() == 'super_admin';
  bool get isActive => adminStatus.toLowerCase() != 'inactive';
}

// Classe metier/utilitaire du module admin.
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
  final AdminPropertyData? property;
}
