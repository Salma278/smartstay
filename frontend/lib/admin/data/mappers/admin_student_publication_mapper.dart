/*
 * Mapper admin:
 * - Ye5ou réponse brute men API
 * - Y7awwelha l'objets domain propres
 * - Yamin fallback ken fama données ناقصة/ghalta
 */
import 'package:smartstay/admin/domain/entities/admin_student_publication.dart';

class AdminStudentPublicationMapper {
  // Classe utilitaire statique: ma n7ebouch instanciation.
  const AdminStudentPublicationMapper._();

  // Transforme réponse list/pagination en objet page côté domain.
  static AdminStudentPublicationPage fromListResponse(
    Map<String, dynamic> body, {
    // Fallbacks pagination ken backend marja3ch valeurs صحيحة.
    required int fallbackStart,
    required int fallbackPageSize,
  }) {
    // `data` = lignes publications. Nfiltriw ghir map valides.
    final rawItems = (body['data'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    // Mapping ligne -> entity domain.
    final items = rawItems.map(fromJson).toList();

    // Meta pagination ken موجودة.
    final meta = body['meta'] as Map<String, dynamic>? ?? const {};
    final pagination = meta['pagination'] as Map<String, dynamic>? ?? const {};

    // Objet final prêt pour UI admin.
    return AdminStudentPublicationPage(
      items: items,
      total: _toInt(pagination['total'], fallback: items.length),
      start: _toInt(pagination['start'], fallback: fallbackStart),
      pageSize: _toInt(pagination['pageSize'], fallback: fallbackPageSize),
    );
  }

  // Mapping d'une publication brute -> entity métier.
  static AdminStudentPublication fromJson(Map<String, dynamic> json) {
    final preferences = json['preferences'] is Map<String, dynamic>
        ? json['preferences'] as Map<String, dynamic>
        : const <String, dynamic>{};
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
      gender: _toString(preferences['gender'], fallback: 'mixed'),
      smoker: preferences['smoker'] == true,
      lifestyle: _toString(preferences['lifestyle'], fallback: 'calme'),
      createdAt: _toDate(json['createdAt']),
      updatedAt: _toDate(json['updatedAt']),
    );
  }

  // Priorité nom:
  // 1) json['name']
  // 2) json['user']['username']
  // 3) fallback 'Etudiant'
  static String _studentName(Map<String, dynamic> json) {
    final directName = _toString(json['name']);
    if (directName.isNotEmpty) return directName;

    final user = json['user'] as Map<String, dynamic>? ?? const {};
    final username = _toString(user['username']);
    if (username.isNotEmpty) return username;

    return 'Etudiant';
  }

  // Mappe action modération texte -> enum domain.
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

  // Convertit date string ISO -> DateTime? (null si invalide).
  static DateTime? _toDate(dynamic value) {
    final raw = _toString(value);
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  // Conversion robuste vers int.
  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  // Conversion robuste vers double.
  static double _toDouble(dynamic value, {double fallback = 0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  // Normalise string (trim) + fallback si vide.
  static String _toString(dynamic value, {String fallback = ''}) {
    final normalized = value?.toString().trim() ?? '';
    return normalized.isEmpty ? fallback : normalized;
  }
}
