/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Contrats repository admin: definissent ce que la couche data doit fournir.
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/entities/admin_student_publication.dart';

abstract class AdminManagementRepository {
  // Execute cette etape metier puis retourne le resultat attendu.
  Future<AdminDashboardData> fetchDashboardData({
    String period = '7d',
    String? from,
    String? to,
  });
  // Execute cette etape metier puis retourne le resultat attendu.
  Future<AdminAccessProfile> fetchAccessProfile();
  // Traite la decision de moderation puis actualise les donnees affichees.
  Future<void> approveLogement(int logementId);
  // Traite la decision de moderation puis actualise les donnees affichees.
  Future<void> rejectLogement(int logementId, {required String reason});

  // Execute l'action d'ecriture puis rafraichit l'interface en cas de succes.
  Future<void> createStudent({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String phone,
  });

  // Execute l'action d'ecriture puis rafraichit l'interface en cas de succes.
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

  // Execute l'action d'ecriture puis rafraichit l'interface en cas de succes.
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
  // Execute l'action d'ecriture puis rafraichit l'interface en cas de succes.
  Future<void> updateUser(int userId, Map<String, dynamic> data);
  // Supprime l'element cible de facon controlee puis met a jour la vue.
  Future<void> deleteUser(int userId, {required String reason});
  // Execute cette etape metier puis retourne le resultat attendu.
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

  // Execute l'action d'ecriture puis rafraichit l'interface en cas de succes.
  Future<void> updateLogement(int logementId, Map<String, dynamic> data);
  // Supprime l'element cible de facon controlee puis met a jour la vue.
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
  // Traite la decision de moderation puis actualise les donnees affichees.
  Future<void> approveLogementUpdateRequest(int requestId);
  // Traite la decision de moderation puis actualise les donnees affichees.
  Future<void> approveLogementDeleteRequest(int requestId);
  // Traite la decision de moderation puis actualise les donnees affichees.
  Future<void> rejectLogementUpdateRequest(
    int requestId, {
    required String reason,
  });
  // Traite la decision de moderation puis actualise les donnees affichees.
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

  // Execute cette etape metier puis retourne le resultat attendu.
  Future<void> resolveReport(int reportId);
  // Execute cette etape metier puis retourne le resultat attendu.
  Future<void> closeReport(int reportId);

  Future<Map<String, dynamic>> getReviews({
    int? logementId,
    String? search,
    int page = 0,
    int pageSize = 25,
  });

  // Supprime l'element cible de facon controlee puis met a jour la vue.
  Future<void> deleteReview(int reviewId);

  // Charge les donnees necessaires puis met a jour l'etat de l'ecran.
  Future<AdminStudentPublicationPage> getColocationRequests({
    String? status,
    int page = 0,
    int pageSize = 25,
  });

  // Supprime l'element cible de facon controlee puis met a jour la vue.
  Future<void> deleteColocationRequest(int requestId);
  // Execute l'action d'ecriture puis rafraichit l'interface en cas de succes.
  Future<void> updateColocationPost(int postId, Map<String, dynamic> data);
  // Supprime l'element cible de facon controlee puis met a jour la vue.
  Future<void> deleteColocationPost(int postId, {required String reason});
  // Traite la decision de moderation puis actualise les donnees affichees.
  Future<void> approveColocationRequest(int requestId);
  // Traite la decision de moderation puis actualise les donnees affichees.
  Future<void> rejectColocationRequest(int requestId, {required String reason});

  // Supprime l'element cible de facon controlee puis met a jour la vue.
  Future<void> deleteMessage(int messageId);
}
