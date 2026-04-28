import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/entities/admin_student_publication.dart';

abstract class AdminManagementRepository {
  Future<AdminDashboardData> fetchDashboardData({
    String period = '7d',
    String? from,
    String? to,
  });
  Future<AdminAccessProfile> fetchAccessProfile();
  Future<void> approveLogement(int logementId);
  Future<void> rejectLogement(int logementId, {required String reason});

  Future<void> createStudent({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
  });

  Future<void> createOwner({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
    String? agencyName,
    String? address,
    String? ownerZone,
  });

  Future<void> createAdmin({
    required String username,
    required String email,
    required String password,
    required String zone,
    bool active = true,
  });

  Future<Map<String, dynamic>> getUsers({
    String? role,
    bool? blocked,
    String? adminStatus,
    String? search,
    int page = 0,
    int pageSize = 25,
  });

  Future<Map<String, dynamic>> getUser(int userId);
  Future<void> updateUser(int userId, Map<String, dynamic> data);
  Future<void> deleteUser(int userId, {required String reason});
  Future<void> blockUser(int userId, bool blocked, {String? reason});

  Future<Map<String, dynamic>> getAuditLogs({
    int page = 0,
    int pageSize = 25,
    String? action,
    String? status,
    String? targetType,
    int? adminUserId,
    String? adminZone,
    String? dateFrom,
    String? dateTo,
    String? search,
  });

  Future<Map<String, dynamic>> getLogements({
    String? city,
    String? moderationStatus,
    String? search,
    int page = 0,
    int pageSize = 25,
  });

  Future<void> updateLogement(int logementId, Map<String, dynamic> data);
  Future<void> deleteLogement(int logementId, {String? reason});
  Future<Map<String, dynamic>> getLogementUpdateRequests({
    String? status,
    String? search,
    int page = 0,
    int pageSize = 25,
  });
  Future<Map<String, dynamic>> getLogementDeleteRequests({
    String? status,
    String? search,
    int page = 0,
    int pageSize = 25,
  });
  Future<void> approveLogementUpdateRequest(int requestId);
  Future<void> approveLogementDeleteRequest(int requestId);
  Future<void> rejectLogementUpdateRequest(
    int requestId, {
    required String reason,
  });
  Future<void> rejectLogementDeleteRequest(
    int requestId, {
    required String reason,
  });

  Future<Map<String, dynamic>> getConversations({
    int page = 0,
    int pageSize = 25,
  });

  Future<Map<String, dynamic>> getReports({
    String? status,
    String? type,
    String? search,
    int page = 0,
    int pageSize = 25,
  });

  Future<void> resolveReport(int reportId);
  Future<void> closeReport(int reportId);

  Future<Map<String, dynamic>> getReviews({
    int? logementId,
    String? search,
    int page = 0,
    int pageSize = 25,
  });

  Future<void> deleteReview(int reviewId);

  Future<AdminStudentPublicationPage> getColocationRequests({
    String? status,
    int page = 0,
    int pageSize = 25,
  });

  Future<void> deleteColocationRequest(int requestId);
  Future<void> approveColocationRequest(int requestId);
  Future<void> rejectColocationRequest(int requestId, {required String reason});

  Future<void> deleteMessage(int messageId);
}
