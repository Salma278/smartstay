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
  });

  final int logementId;
  final String title;
  final double? relevanceScore;
  final List<String> reasons;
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
  });

  final String answer;
  final String intent;
  final String? action;
  final Map<String, dynamic> entities;
  final bool requiresConfirmation;
  final List<AssistantApiOption> options;
  final List<AssistantApiRecommendation> recommendations;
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

    return AssistantApiResult(
      answer: answer,
      intent: intent,
      action: action,
      entities: responseEntities,
      requiresConfirmation: requiresConfirmation,
      options: options,
      recommendations: recommendations,
    );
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

          return AssistantApiRecommendation(
            logementId: logementId,
            title: title,
            relevanceScore: relevanceScore,
            reasons: reasons,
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
}
