enum AdminPublicationModerationAction { create, update, delete }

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
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPending => status.trim().toLowerCase() == 'pending';
}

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
