/*
 * TUN (Assistant Frontend):
 * - Service IA Gemini/LLM: génération réponses selon contexte.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:smartstay/services/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_engine.dart';

enum GeminiResponseStyle { french, tunisianLatin, tunisianArabic }

class GeminiAssistantService {
  GeminiAssistantService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const String _model = 'gemini-1.5-flash';

  Future<String?> generateAdvice({
    required String userMessage,
    required GeminiResponseStyle responseStyle,
    required List<AssistantRecommendation> lastLogementResults,
    required List<AssistantApiMatch> lastRoommateResults,
  }) async {
    final resultsSummary = _buildResultsSummary(
      logements: lastLogementResults,
      roommates: lastRoommateResults,
    );
    final prompt = '''
You are a professional assistant for a student housing and colocation app.
Answer only about logement/colocation.
Use only the provided data.
Do not invent facts.
Be short, clear, and helpful.
Language style: ${_styleLabel(responseStyle)}.

User asked: $userMessage

Available results:
$resultsSummary

Give advice based on:
- score
- matched filters
- missing filters
- city
- budget if available
- rating/verified if available
- availability if available.
''';
    return _safeCall(prompt);
  }

  Future<String?> generateOwnerMessage({
    required GeminiResponseStyle responseStyle,
    String? logementTitle,
    String? ownerName,
  }) async {
    final prompt = '''
Write a polite message to a property owner about a student logement.
Language style: ${_styleLabel(responseStyle)}.
Ask about:
- availability
- rent/loyer
- charges
- visit possibility
Keep it short and respectful.
Known context:
- logementTitle: ${logementTitle ?? "unknown"}
- ownerName: ${ownerName ?? "unknown"}
''';
    return _safeCall(prompt);
  }

  Future<String?> generateBinomeMessage({
    required GeminiResponseStyle responseStyle,
    String? studentName,
  }) async {
    final prompt = '''
Write a polite message to a potential roommate/binome for colocation.
Language style: ${_styleLabel(responseStyle)}.
Ask about:
- budget
- lifestyle/rhythm
- rules
- preferences
Keep it short and friendly.
Known context:
- studentName: ${studentName ?? "unknown"}
''';
    return _safeCall(prompt);
  }

  Future<String?> generateAgentMessage({
    required GeminiResponseStyle responseStyle,
    String? city,
    int? budget,
  }) async {
    final prompt = '''
Write a polite and professional message to a housing agent.
Language style: ${_styleLabel(responseStyle)}.
Goal: ask for suitable student housing offers.
Include:
- preferred city
- budget
- preferred type (studio/appartement/colocation)
- request for a visit and required documents
Keep it short, clear, and respectful.
Known context:
- city: ${city ?? "unknown"}
- budget: ${budget?.toString() ?? "unknown"}
''';
    return _safeCall(prompt);
  }

  Future<String?> generateOwnerReservationReply({
    required GeminiResponseStyle responseStyle,
    required String scenario,
    String? logementTitle,
  }) async {
    final prompt = '''
Write a professional message from an owner to a student about reservation.
Language style: ${_styleLabel(responseStyle)}.
Scenario: $scenario.
Keep it short, respectful, and actionable.
Include clear next step.
Known context:
- logementTitle: ${logementTitle ?? "unknown"}
''';
    return _safeCall(prompt);
  }

  Future<String?> _safeCall(String prompt) async {
    final apiKey = const String.fromEnvironment('GEMINI_API_KEY').trim();
    if (apiKey.isEmpty) return null;
    final text = await _callGemini(prompt, apiKey);
    if (text == null) return null;
    if (_isUnsafe(text)) return null;
    return text.trim();
  }

  Future<String?> _callGemini(String prompt, String apiKey) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent?key=$apiKey',
    );
    try {
      final res = await _client.post(
        uri,
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'generationConfig': {
            'temperature': 0.3,
            'maxOutputTokens': 220,
          },
          'contents': [
            {
              'role': 'user',
              'parts': [
                {'text': prompt},
              ],
            },
          ],
        }),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = jsonDecode(res.body);
      final candidates = body is Map<String, dynamic> ? body['candidates'] as List? : null;
      if (candidates == null || candidates.isEmpty) return null;
      final first = candidates.first;
      if (first is! Map<String, dynamic>) return null;
      final content = first['content'];
      if (content is! Map<String, dynamic>) return null;
      final parts = content['parts'] as List?;
      if (parts == null || parts.isEmpty) return null;
      final text = parts
          .map((e) => (e is Map<String, dynamic> ? (e['text']?.toString() ?? '') : ''))
          .join('\n')
          .trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  String _buildResultsSummary({
    required List<AssistantRecommendation> logements,
    required List<AssistantApiMatch> roommates,
  }) {
    final l = logements.take(3).map((r) {
      final score = (r.globalScore ?? r.score).round();
      return '- logement ${r.property.nom}: score $score%, city ${r.property.lieu}, '
          'matched ${r.matchedFilters.join(" + ")}, missing ${r.missingFilters.join(" + ")}, '
          'price ${r.property.prix}, rating ${r.property.note}';
    }).join('\n');
    final m = roommates.take(3).map((r) {
      return '- binome ${r.name}: score ${r.score}%, city ${r.city}, budget ${r.budget ?? "-"}, '
          'matched ${r.matchedCriteria.join(" + ")}, missing ${r.missingCriteria.join(" + ")}';
    }).join('\n');
    return [if (l.isNotEmpty) l, if (m.isNotEmpty) m].join('\n');
  }

  bool _isUnsafe(String text) {
    final t = text.trim();
    if (t.isEmpty) return true;
    if (RegExp(r'[\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uac00-\ud7af]').hasMatch(t)) {
      return true;
    }
    final lower = t.toLowerCase();
    if (RegExp(r'\b(recipe|pizza|weather|stock|bitcoin|shopping|iphone)\b').hasMatch(lower)) {
      return true;
    }
    return false;
  }

  String _styleLabel(GeminiResponseStyle style) {
    switch (style) {
      case GeminiResponseStyle.french:
        return 'French';
      case GeminiResponseStyle.tunisianLatin:
        return 'Tunisian Latin (Arabizi)';
      case GeminiResponseStyle.tunisianArabic:
        return 'Tunisian Arabic script';
    }
  }
}
