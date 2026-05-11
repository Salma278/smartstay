/*
 * TUN: Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
enum AdminPublicationModerationAction { create, update, delete }

// Classe metier/utilitaire du module admin.
class AdminStudentPublication {
  const AdminStudentPublication({
    required this.id,
    required this.studentName,
    required this.city,
    required this.wilaya,
    required this.logementType,
    required this.budget,
    required this.status,
    required this.description,
    required this.moderationAction,
    this.gender = 'mixed',
    this.smoker = false,
    this.lifestyle = 'calme',
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String studentName;
  final String city;
  final String wilaya;
  final String logementType;
  final double budget;
  final String status;
  final String description;
  final AdminPublicationModerationAction moderationAction;
  final String gender;
  final bool smoker;
  final String lifestyle;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPending =>
      status.trim().toLowerCase() == 'pending' ||
      moderationAction == AdminPublicationModerationAction.update ||
      moderationAction == AdminPublicationModerationAction.delete;
}

// Widget page: point d'entree de cet ecran admin.
class AdminStudentPublicationPage {
  const AdminStudentPublicationPage({
    required this.items,
    required this.total,
    required this.start,
    required this.pageSize,
  });

  final List<AdminStudentPublication> items;
  final int total;
  final int start;
  final int pageSize;
}
