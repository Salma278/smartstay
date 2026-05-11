/*
 * TUN (Assistant Frontend):
 * - Client API assistant: appels HTTP vers backend agent-ia.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/core/di/injection_container.dart';
import 'package:smartstay/core/network/api_auth_interceptor.dart';

class AssistantApiRecommendation {
  const AssistantApiRecommendation({
    required this.logementId,
    required this.title,
    required this.relevanceScore,
    required this.reasons,
    this.filterMatchScore,
    this.budgetMatchScore,
    this.locationMatchScore,
    this.globalScore,
    this.matchedFilters = const [],
    this.missingFilters = const [],
    this.shortReason,
  });

  final int logementId;
  final String title;
  final double? relevanceScore;
  final List<String> reasons;
  final int? filterMatchScore;
  final int? budgetMatchScore;
  final int? locationMatchScore;
  final double? globalScore;
  final List<String> matchedFilters;
  final List<String> missingFilters;
  final String? shortReason;
}

class AssistantApiMatch {
  const AssistantApiMatch({
    required this.userId,
    required this.name,
    required this.city,
    required this.budget,
    required this.score,
    required this.reason,
    required this.adviceStatus,
    required this.adviceText,
    required this.confidenceStatus,
    required this.confidenceLabel,
    required this.averageRating,
    required this.reviewsCount,
    this.roommateMatchScore,
    this.matchedCriteria = const [],
    this.missingCriteria = const [],
  });

  final int userId;
  final String name;
  final String city;
  final int? budget;
  final int score;
  final String reason;
  final String adviceStatus;
  final String adviceText;
  final String confidenceStatus;
  final String confidenceLabel;
  final double? averageRating;
  final int reviewsCount;
  final int? roommateMatchScore;
  final List<String> matchedCriteria;
  final List<String> missingCriteria;
}

class AssistantApiProfile {
  const AssistantApiProfile({
    required this.userId,
    required this.name,
    required this.role,
    required this.city,
    required this.averageRating,
    required this.reviewsCount,
    this.email,
    this.phone,
    this.verified = false,
  });

  final int userId;
  final String name;
  final String role;
  final String city;
  final double? averageRating;
  final int reviewsCount;
  final String? email;
  final String? phone;
  final bool verified;
}

class AssistantApiResult {
  const AssistantApiResult({
    required this.answer,
    required this.intent,
    required this.action,
    required this.entities,
    required this.requiresConfirmation,
    required this.options,
    required this.recommendations,
    required this.matches,
    required this.profiles,
  });

  final String answer;
  final String intent;
  final String? action;
  final Map<String, dynamic> entities;
  final bool requiresConfirmation;
  final List<AssistantApiOption> options;
  final List<AssistantApiRecommendation> recommendations;
  final List<AssistantApiMatch> matches;
  final List<AssistantApiProfile> profiles;
}

class AssistantApiOption {
  const AssistantApiOption({required this.id, required this.title, this.city});

  final int id;
  final String title;
  final String? city;
}

class AssistantApiService {
  AssistantApiService();
  final _getSavedSessionUseCase = InjectionContainer.I.auth.getSavedSessionUseCase;

  Future<List<AssistantApiProfile>> fetchProfileDirectory({
    String? query,
    String? role,
    int limit = 100,
  }) async {
    final session = await _getSavedSessionUseCase();
    if (session == null || session.token.trim().isEmpty) {
      throw Exception('Connecte-toi pour rechercher des profils.');
    }

    final safeLimit = limit.clamp(1, 500);
    final response = await http
        .get(
          Uri.parse(AppSetting.apiUrl('/agent-ia/profile-directory')).replace(
            queryParameters: {
              if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
              if (role != null && role.trim().isNotEmpty) 'role': role.trim(),
              'limit': '$safeLimit',
            },
          ),
          headers: {
            ...ApiAuthInterceptor.withAuthorization(
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              token: session.token,
            ),
          },
        )
        .timeout(const Duration(seconds: 20));

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final rawProfiles = data['profiles'];
    if (rawProfiles is! List) return const [];

    return rawProfiles
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final rawId = item['userId'] ?? item['id'];
          final userId = rawId is num
              ? rawId.toInt()
              : int.tryParse(rawId?.toString() ?? '');
          if (userId == null) return null;
          return AssistantApiProfile(
            userId: userId,
            name: (item['name'] ?? '').toString(),
            role: (item['role'] ?? '').toString(),
            city: (item['city'] ?? '').toString(),
            averageRating: (item['averageRating'] as num?)?.toDouble(),
            reviewsCount: (item['reviewsCount'] as num?)?.toInt() ?? 0,
            email: item['email']?.toString(),
            phone: item['phone']?.toString(),
            verified: item['verified'] == true,
          );
        })
        .whereType<AssistantApiProfile>()
        .toList();
  }

  Future<AssistantApiResult> sendMessage(
    String message, {
    String? sessionId,
    int? logementId,
    Map<String, dynamic>? entities,
    bool confirmBooking = false,
    bool confirmAction = false,
  }) async {
    final session = await _getSavedSessionUseCase();
    if (session == null || session.token.trim().isEmpty) {
      throw Exception('Connecte-toi pour utiliser l’assistant IA.');
    }

    final response = await http
        .post(
          Uri.parse(AppSetting.apiUrl('/agent-ia/chat')),
          headers: {
            ...ApiAuthInterceptor.withAuthorization(
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              token: session.token,
            ),
          },
          body: jsonEncode({
            'message': message.trim(),
            if (sessionId != null && sessionId.trim().isNotEmpty)
              'sessionId': sessionId.trim(),
            ...?switch (logementId) {
              final id? => <String, dynamic>{'logementId': id},
              _ => null,
            },
            if (entities != null && entities.isNotEmpty) 'entities': entities,
            if (confirmBooking) 'confirmBooking': true,
            if (confirmAction) 'confirmAction': true,
          }),
        )
        .timeout(const Duration(seconds: 20));

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final answer = data['answer']?.toString().trim() ?? '';
    if (answer.isEmpty) {
      throw Exception('Réponse IA vide.');
    }
    final intent = data['intent']?.toString() ?? 'general';
    final action = data['action']?.toString();
    final responseEntities = data['entities'] is Map<String, dynamic>
        ? data['entities'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final requiresConfirmation = data['requiresConfirmation'] == true;
    final options = _extractOptions(data);

    final recommendations = _extractRecommendations(data);
    final matches = _extractMatches(body, data);
    final profiles = _extractProfiles(body, data);

    return AssistantApiResult(
      answer: answer,
      intent: intent,
      action: action,
      entities: responseEntities,
      requiresConfirmation: requiresConfirmation,
      options: options,
      recommendations: recommendations,
      matches: matches,
      profiles: profiles,
    );
  }

  Future<void> syncMessages(
    List<Map<String, dynamic>> messages, {
    String? sessionId,
  }) async {
    if (messages.isEmpty) return;

    final session = await _getSavedSessionUseCase();
    if (session == null || session.token.trim().isEmpty) {
      return;
    }

    final response = await http
        .post(
          Uri.parse(AppSetting.apiUrl('/agent-ia/messages')),
          headers: {
            ...ApiAuthInterceptor.withAuthorization(
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              token: session.token,
            ),
          },
          body: jsonEncode({
            if (sessionId != null && sessionId.trim().isNotEmpty)
              'sessionId': sessionId.trim(),
            'messages': messages,
          }),
        )
        .timeout(const Duration(seconds: 10));

    final body = _decodeBody(response);
    _ensureSuccess(response, body);
  }

  Future<void> resetConversation({String? sessionId}) async {
    final session = await _getSavedSessionUseCase();
    if (session == null || session.token.trim().isEmpty) {
      return;
    }

    try {
      await http
          .post(
            Uri.parse(AppSetting.apiUrl('/agent-ia/reset')),
            headers: {
              ...ApiAuthInterceptor.withAuthorization(
                headers: const {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
                token: session.token,
              ),
            },
            body: jsonEncode({
              if (sessionId != null && sessionId.trim().isNotEmpty)
                'sessionId': sessionId.trim(),
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Reset endpoint is optional. Ignore failures for local-only UX.
    }
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    if (response.body.trim().isEmpty) {
      return const {};
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return const {};
  }

  void _ensureSuccess(http.Response response, Map<String, dynamic> body) {
    ApiAuthInterceptor.throwIfUnauthorized(
      response,
      requestedRoute: '/NavigatorScreen',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }

    final message =
        body['error']?.toString() ??
        body['message']?.toString() ??
        'Erreur serveur (${response.statusCode})';
    throw Exception(message);
  }

  List<AssistantApiRecommendation> _extractRecommendations(
    Map<String, dynamic> data,
  ) {
    final context = data['context'];
    if (context is! Map<String, dynamic>) {
      return const [];
    }

    final logements = context['logements'];
    if (logements is! List) {
      return const [];
    }

    return logements
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final rawId = item['id'];
          final logementId = rawId is num ? rawId.toInt() : null;
          if (logementId == null) {
            return null;
          }

          final title = item['title']?.toString() ?? '';
          final relevanceScore =
              (item['relevanceScore'] as num?)?.toDouble() ??
              (item['matchScore'] as num?)?.toDouble();

          final reasons = <String>[];
          final rawReasons = item['relevanceReasons'];
          if (rawReasons is List) {
            reasons.addAll(
              rawReasons
                  .map((r) => r?.toString().trim() ?? '')
                  .where((r) => r.isNotEmpty),
            );
          }
          final matchedFilters = (item['matchedFilters'] is List)
              ? (item['matchedFilters'] as List)
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .toList()
              : const <String>[];
          final missingFilters = (item['missingFilters'] is List)
              ? (item['missingFilters'] as List)
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .toList()
              : const <String>[];

          return AssistantApiRecommendation(
            logementId: logementId,
            title: title,
            relevanceScore: relevanceScore,
            reasons: reasons,
            filterMatchScore: (item['filterMatchScore'] as num?)?.toInt(),
            budgetMatchScore: (item['budgetMatchScore'] as num?)?.toInt(),
            locationMatchScore: (item['locationMatchScore'] as num?)?.toInt(),
            globalScore: (item['globalScore'] as num?)?.toDouble(),
            matchedFilters: matchedFilters,
            missingFilters: missingFilters,
            shortReason: item['shortReason']?.toString(),
          );
        })
        .whereType<AssistantApiRecommendation>()
        .toList();
  }

  List<AssistantApiOption> _extractOptions(Map<String, dynamic> data) {
    final rawOptions = data['options'];
    if (rawOptions is! List) {
      return const [];
    }

    return rawOptions
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final id = (item['id'] as num?)?.toInt();
          if (id == null) return null;
          final title = item['title']?.toString().trim();
          if (title == null || title.isEmpty) return null;
          return AssistantApiOption(
            id: id,
            title: title,
            city: item['city']?.toString(),
          );
        })
        .whereType<AssistantApiOption>()
        .toList();
  }

  List<AssistantApiMatch> _extractMatches(
    Map<String, dynamic> body,
    Map<String, dynamic> data,
  ) {
    dynamic rawMatches = body['matches'];
    if (rawMatches is! List) {
      rawMatches = data['matches'];
    }
    if (rawMatches is! List) {
      final context = data['context'];
      if (context is Map<String, dynamic>) {
        rawMatches = context['matches'];
      }
    }
    if (rawMatches is! List) return const [];

    return rawMatches
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final userMap = item['user'] is Map<String, dynamic>
              ? item['user'] as Map<String, dynamic>
              : const <String, dynamic>{};
          final rawUserId = item['userId'] ?? userMap['id'];
          final userId = rawUserId is num
              ? rawUserId.toInt()
              : int.tryParse(rawUserId?.toString() ?? '');
          if (userId == null) return null;

          final rawBudget = item['budget'] ?? userMap['budget'];
          final budget = rawBudget is num
              ? rawBudget.toInt()
              : int.tryParse(rawBudget?.toString() ?? '');

          final rawScore = item['score'];
          final score = rawScore is num
              ? rawScore.toInt()
              : int.tryParse(rawScore?.toString() ?? '') ?? 0;

          return AssistantApiMatch(
            userId: userId,
            name:
                (item['name'] ?? userMap['name'] ?? userMap['username'] ?? '')
                    .toString(),
            city: (item['city'] ?? userMap['city'] ?? '').toString(),
            budget: budget,
            score: score,
            reason: (item['reason'] ?? '').toString(),
            adviceStatus: (item['adviceStatus'] ?? '').toString(),
            adviceText: (item['adviceText'] ?? '').toString(),
            confidenceStatus: (item['confidenceStatus'] ?? '').toString(),
            confidenceLabel: (item['confidenceLabel'] ?? '').toString(),
            averageRating: (item['averageRating'] as num?)?.toDouble(),
            reviewsCount: (item['reviewsCount'] as num?)?.toInt() ?? 0,
            roommateMatchScore: (item['roommateMatchScore'] as num?)?.toInt(),
            matchedCriteria: (item['matchedCriteria'] is List)
                ? (item['matchedCriteria'] as List)
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .toList()
                : const [],
            missingCriteria: (item['missingCriteria'] is List)
                ? (item['missingCriteria'] as List)
                    .map((e) => e?.toString().trim() ?? '')
                    .where((e) => e.isNotEmpty)
                    .toList()
                : const [],
          );
        })
        .whereType<AssistantApiMatch>()
        .toList();
  }

  List<AssistantApiProfile> _extractProfiles(
    Map<String, dynamic> body,
    Map<String, dynamic> data,
  ) {
    dynamic rawProfiles = body['profiles'];
    if (rawProfiles is! List) rawProfiles = data['profiles'];
    if (rawProfiles is! List) rawProfiles = data['users'];
    if (rawProfiles is! List) {
      final context = data['context'];
      if (context is Map<String, dynamic>) {
        rawProfiles = context['profiles'] ?? context['users'];
      }
    }
    if (rawProfiles is! List) return const [];

    return rawProfiles
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final user = item['user'] is Map<String, dynamic>
              ? item['user'] as Map<String, dynamic>
              : const <String, dynamic>{};
          final rawId = item['userId'] ?? item['id'] ?? user['id'];
          final userId = rawId is num
              ? rawId.toInt()
              : int.tryParse(rawId?.toString() ?? '');
          if (userId == null) return null;

          final role = (item['role'] ?? item['type'] ?? user['user_role'] ?? '').toString();
          final rating = (item['averageRating'] as num?)?.toDouble();
          final reviewsCount = (item['reviewsCount'] as num?)?.toInt() ?? 0;

          return AssistantApiProfile(
            userId: userId,
            name: (item['name'] ?? user['username'] ?? '').toString(),
            role: role,
            city: (item['city'] ?? user['city'] ?? '').toString(),
            averageRating: rating,
            reviewsCount: reviewsCount,
            email: (item['email'] ?? user['email'])?.toString(),
            phone: (item['phone'] ?? user['phone'])?.toString(),
            verified: item['verified'] == true || (rating != null && rating >= 4),
          );
        })
        .whereType<AssistantApiProfile>()
        .toList();
  }
}
