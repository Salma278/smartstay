import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/constants/app_setting.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';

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
    required this.recommendations,
  });

  final String answer;
  final List<AssistantApiRecommendation> recommendations;
}

class AssistantApiService {
  AssistantApiService({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository();

  final ApiAuthRepository _authRepository;

  Future<AssistantApiResult> sendMessage(String message) async {
    final session = await _authRepository.getSavedSession();
    if (session == null || session.token.trim().isEmpty) {
      throw Exception('Connecte-toi pour utiliser l’assistant IA.');
    }

    final response = await http
        .post(
          Uri.parse(AppSetting.apiUrl('/agent-ia/chat')),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer ${session.token}',
          },
          body: jsonEncode({'message': message.trim()}),
        )
        .timeout(const Duration(seconds: 20));

    final body = _decodeBody(response);
    _ensureSuccess(response, body);

    final data = body['data'] as Map<String, dynamic>? ?? const {};
    final answer = data['answer']?.toString().trim() ?? '';
    if (answer.isEmpty) {
      throw Exception('Réponse IA vide.');
    }

    final recommendations = _extractRecommendations(data);

    return AssistantApiResult(answer: answer, recommendations: recommendations);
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
          final relevanceScore = (item['relevanceScore'] as num?)?.toDouble();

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
}

