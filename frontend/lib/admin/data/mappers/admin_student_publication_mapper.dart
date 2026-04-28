import 'package:smartstay/admin/domain/entities/admin_student_publication.dart';

class AdminStudentPublicationMapper {
  const AdminStudentPublicationMapper._();

  static AdminStudentPublicationPage fromListResponse(
    Map<String, dynamic> body, {
    required int fallbackStart,
    required int fallbackPageSize,
  }) {
    final rawItems = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final items = rawItems.map(fromJson).toList();
    final meta = body['meta'] as Map<String, dynamic>? ?? const {};
    final pagination = meta['pagination'] as Map<String, dynamic>? ?? const {};

    return AdminStudentPublicationPage(
      items: items,
      total: _toInt(pagination['total'], fallback: items.length),
      start: _toInt(pagination['start'], fallback: fallbackStart),
      pageSize: _toInt(pagination['pageSize'], fallback: fallbackPageSize),
    );
  }

  static AdminStudentPublication fromJson(Map<String, dynamic> json) {
    return AdminStudentPublication(
      id: _toInt(json['id']),
      studentName: _studentName(json),
      city: _toString(json['city']),
      wilaya: _toString(json['wilaya']),
      logementType: _toString(json['logementType']),
      budget: _toDouble(json['budget']),
      status: _toString(json['status'], fallback: 'pending'),
      description: _toString(json['description']),
      moderationAction: _toAction(json['moderationAction']),
      createdAt: _toDate(json['createdAt']),
      updatedAt: _toDate(json['updatedAt']),
    );
  }

  static String _studentName(Map<String, dynamic> json) {
    final directName = _toString(json['name']);
    if (directName.isNotEmpty) return directName;

    final user = json['user'] as Map<String, dynamic>? ?? const {};
    final username = _toString(user['username']);
    if (username.isNotEmpty) return username;

    return 'Etudiant';
  }

  static AdminPublicationModerationAction _toAction(dynamic value) {
    switch (_toString(value).toLowerCase()) {
      case 'update':
        return AdminPublicationModerationAction.update;
      case 'delete':
        return AdminPublicationModerationAction.delete;
      default:
        return AdminPublicationModerationAction.create;
    }
  }

  static DateTime? _toDate(dynamic value) {
    final raw = _toString(value);
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static double _toDouble(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static String _toString(dynamic value, {String fallback = ''}) {
    final normalized = value?.toString().trim() ?? '';
    return normalized.isEmpty ? fallback : normalized;
  }
}
