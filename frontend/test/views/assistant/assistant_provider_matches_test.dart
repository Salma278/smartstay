import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartstay/services/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_engine.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/services/assistant/gemini_assistant_service.dart';
import 'package:smartstay/views/assistant/provider/assistant_provider.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

class _FakeAssistantApiService extends AssistantApiService {
  _FakeAssistantApiService(this._results);

  final List<AssistantApiResult> _results;
  int _index = 0;

  @override
  Future<AssistantApiResult> sendMessage(
    String message, {
    String? sessionId,
    int? logementId,
    Map<String, dynamic>? entities,
    bool confirmBooking = false,
    bool confirmAction = false,
  }) async {
    final pos = _index < _results.length ? _index : _results.length - 1;
    _index++;
    return _results[pos];
  }
}

class _FakeGeminiAssistantService extends GeminiAssistantService {
  _FakeGeminiAssistantService({
    this.adviceResponse,
    this.ownerResponse,
  });

  final String? adviceResponse;
  final String? ownerResponse;
  int adviceCalls = 0;
  int ownerCalls = 0;
  int binomeCalls = 0;

  @override
  Future<String?> generateAdvice({
    required String userMessage,
    required GeminiResponseStyle responseStyle,
    required List<AssistantRecommendation> lastLogementResults,
    required List<AssistantApiMatch> lastRoommateResults,
  }) async {
    adviceCalls++;
    return adviceResponse;
  }

  @override
  Future<String?> generateOwnerMessage({
    required GeminiResponseStyle responseStyle,
    String? logementTitle,
    String? ownerName,
  }) async {
    ownerCalls++;
    return ownerResponse;
  }

  @override
  Future<String?> generateBinomeMessage({
    required GeminiResponseStyle responseStyle,
    String? studentName,
  }) async {
    binomeCalls++;
    return null;
  }
}

Property _property() {
  return Property(
    id: 'p1',
    logementId: 1,
    nom: 'Studio Centre',
    type: 'studio',
    lieu: 'Tunis',
    prix: 500,
    note: 4.2,
    imageUrl: '',
    description: 'desc',
    distance: '1.2km',
    facilities: const [],
  );
}

Property _propertyWith({
  required int id,
  required String name,
  required String city,
  required List<String> facilities,
  List<String> rules = const [],
}) {
  return Property(
    id: 'p$id',
    logementId: id,
    nom: name,
    type: 'studio',
    lieu: city,
    prix: 450,
    note: 4.2,
    imageUrl: '',
    description: 'desc',
    distance: '1.2km',
    facilities: facilities,
    rules: rules,
  );
}

AssistantApiResult _resultWithMatches(List<AssistantApiMatch> matches) {
  return AssistantApiResult(
    answer: 'Voici des profils compatibles',
    intent: 'AFTER_MATCH_FOUND_SHOW',
    action: null,
    entities: const {},
    requiresConfirmation: false,
    options: const [],
    recommendations: const [],
    matches: matches,
    profiles: const [],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('provider updates matches on each response, including follow-up warini', () async {
    final firstMatches = [
      const AssistantApiMatch(
        userId: 10,
        name: 'Ahmed',
        city: 'Beja',
        budget: 280,
        score: 90,
        reason: 'meme ville',
        adviceStatus: 'recommended',
        adviceText: '✅ Recommandé',
        confidenceStatus: 'high',
        confidenceLabel: '🔥 Confiance élevée',
        averageRating: 4.7,
        reviewsCount: 9,
      ),
    ];
    final secondMatches = [
      const AssistantApiMatch(
        userId: 11,
        name: 'Sarra',
        city: 'Tunis',
        budget: 300,
        score: 82,
        reason: 'budget proche',
        adviceStatus: 'recommended',
        adviceText: '✅ Recommandé',
        confidenceStatus: 'high',
        confidenceLabel: '🔥 Confiance élevée',
        averageRating: 4.5,
        reviewsCount: 12,
      ),
      const AssistantApiMatch(
        userId: 12,
        name: 'Youssef',
        city: 'Tunis',
        budget: 290,
        score: 79,
        reason: 'style calme',
        adviceStatus: 'recommended',
        adviceText: '✅ Recommandé',
        confidenceStatus: 'medium',
        confidenceLabel: '👍 Confiance moyenne',
        averageRating: 3.9,
        reviewsCount: 4,
      ),
    ];

    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(firstMatches),
        _resultWithMatches(secondMatches),
      ]),
    );

    await provider.sendMessage('coloc');
    expect(provider.matches.length, 1);
    expect(provider.messages.last.matches.length, 1);
    expect(provider.messages.last.matches.first.userId, 10);

    await provider.sendMessage('warini');
    expect(provider.matches.length, 2);
    expect(provider.messages.last.matches.length, 2);
    expect(provider.messages.last.matches.first.userId, 11);
  });

  test('exact match with filters returns confirmed strict results', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'A',
          city: 'Jendouba',
          facilities: const ['wifi', 'parking', 'climatisation'],
        ),
        _propertyWith(
          id: 2,
          name: 'B',
          city: 'Jendouba',
          facilities: const ['wifi'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const []),
      ]),
    );

    await provider.sendMessage('logement a Jendouba avec wifi parking climatisation');
    final last = provider.messages.last;
    expect(last.text, contains('J’ai compris'));
    expect(last.recommendations, isNotEmpty);
    expect(last.recommendations.first.property.nom, 'A');
    expect(last.recommendations.first.filterMatchScore, 100);
  });

  test('no exact match returns relaxation suggestion and ranked partial matches', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'A',
          city: 'Jendouba',
          facilities: const ['wifi', 'parking'],
        ),
        _propertyWith(
          id: 2,
          name: 'B',
          city: 'Jendouba',
          facilities: const ['wifi'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const []),
      ]),
    );

    await provider.sendMessage('logement a Jendouba wifi parking climatisation');
    final last = provider.messages.last;
    expect(last.text, contains('Je n’ai pas trouvé de logement'));
    expect(last.text, contains('résultats les plus proches'));
    expect(last.recommendations.length, 2);
    expect(last.recommendations.first.matchedFilters.length, 2);
    expect(last.recommendations.first.missingFilters, contains('Climatisation'));
    expect(last.recommendations.first.filterMatchScore, greaterThan(60));
  });

  test('unsupported animaux acceptes asks clarification for supported opposite filter', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const []),
      ]),
    );

    await provider.sendMessage('je veux un logement animaux acceptes');
    expect(
      provider.messages.last.text,
      contains('Actuellement, je peux filtrer seulement: Pas d\'animaux'),
    );
  });

  test('nlawej 3la binome detects roommate intent with tunisian latin response', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const []),
      ]),
    );
    await provider.sendMessage('nlawej 3la binome');
    expect(provider.messages.last.text, contains('ma3loumet ad9a9'));
  });

  test('je veux binome detects roommate intent with french response', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const []),
      ]),
    );
    await provider.sendMessage('je veux binome');
    expect(provider.messages.last.text, contains('coordonnées'));
  });

  test('نحب binome detects roommate intent with arabic response', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const []),
      ]),
    );
    await provider.sendMessage('نحب binome');
    expect(provider.messages.last.text, contains('معطيات أدق'));
  });

  test('nheb logement w binome detects both intents', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const []),
      ]),
    );
    await provider.sendMessage('nheb logement w binome');
    expect(
      provider.messages.any((m) => m.intent == 'search_both'),
      isTrue,
    );
  });

  test('out-of-scope french is rejected professionally', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('je veux manger');
    expect(provider.messages.last.intent, 'scope_guard');
    expect(provider.messages.last.text, contains('app logement'));
  });

  test('out-of-scope tunisian latin is rejected professionally', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('nheb nekel');
    expect(provider.messages.last.intent, 'scope_guard');
    expect(provider.messages.last.text, contains('appli logement'));
  });

  test('out-of-scope arabic is rejected professionally', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('نحب ناكل');
    expect(provider.messages.last.intent, 'scope_guard');
    expect(provider.messages.last.text, contains('أنا تطبيق logement'));
  });

  test('weather request with city is redirected to housing search', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('ta9s fi Jendouba');
    expect(provider.messages.last.intent, 'search_logements');
  });

  test('shopping request is out of scope', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('je veux acheter téléphone');
    expect(provider.messages.last.intent, 'scope_guard');
  });

  test('ambiguous housing-related query asks clarification', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('budget 400');
    expect(provider.messages.last.intent, 'clarify_housing');
  });

  test('in-scope logement still works', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'A',
          city: 'Jendouba',
          facilities: const ['wifi'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('nheb logement feha wifi fi jendouba');
    expect(provider.messages.last.intent, 'search_logements');
  });

  test('in-scope colocation still works', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('je veux binome');
    expect(provider.messages.last.intent, 'recommend_roommates');
  });

  test('colocation query routes to colocation logement flow', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Coloc Jendouba',
          city: 'Jendouba',
          facilities: const ['wifi'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('je veux colocation a jendouba');
    expect(provider.messages.last.intent, 'recommend_roommates');
  });

  test('coloc keyword returns roommate follow-up result intent', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('coloc');
    expect(provider.messages.last.intent, 'recommend_roommates');
  });

  test('colocation keyword targets colocation logement flow', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Colocation Jendouba',
          city: 'Jendouba',
          facilities: const ['wifi'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('colocation');
    expect(provider.messages.last.intent, 'recommend_roommates');
  });

  test('roommate results include roommate metadata fields', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const [
          AssistantApiMatch(
            userId: 21,
            name: 'Moez',
            city: 'Tunis',
            budget: 320,
            score: 74,
            roommateMatchScore: 88,
            matchedCriteria: ['Tunis', 'Non fumeur'],
            missingCriteria: ['Heures calmes'],
            reason: 'Compatible',
            adviceStatus: 'recommended',
            adviceText: 'ok',
            confidenceStatus: 'high',
            confidenceLabel: 'high',
            averageRating: 4.0,
            reviewsCount: 2,
          ),
        ]),
      ]),
    );
    await provider.sendMessage('je cherche colocataire a tunis budget 350');
    final match = provider.messages.last.matches.first;
    expect(match.roommateMatchScore, 88);
    expect(match.matchedCriteria, contains('Tunis'));
    expect(match.missingCriteria, contains('Heures calmes'));
  });

  test('generate owner message formal french', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('donne moi message formel pour propriétaire');
    expect(provider.messages.last.intent, 'communication_draft');
    expect(provider.messages.last.text, contains('Bonjour'));
    expect(provider.messages.last.text, contains('loyer'));
  });

  test('generate owner message tunisian latin', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('aaweni nkteb message lel owner');
    expect(provider.messages.last.intent, 'communication_draft');
    expect(provider.messages.last.text, contains('ena'));
  });

  test('generate binome intro message', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('nheb nb3ath message lel binome');
    expect(provider.messages.last.intent, 'communication_draft');
    expect(provider.messages.last.text, contains('binome'));
  });

  test('profile lookup by student name', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const [
          AssistantApiMatch(
            userId: 10,
            name: 'Ahmed',
            city: 'Beja',
            budget: 300,
            score: 80,
            reason: 'ok',
            adviceStatus: 'recommended',
            adviceText: 'ok',
            confidenceStatus: 'high',
            confidenceLabel: 'high',
            averageRating: 4.7,
            reviewsCount: 9,
          ),
        ]),
      ]),
    );
    await provider.sendMessage('coloc');
    await provider.sendMessage('a3tini ma3loumet 3la Ahmed');
    expect(provider.messages.last.intent, 'profile_insight');
    expect(provider.messages.last.text, contains('Rating'));
  });

  test('profile lookup tolerates "profle" typo before name', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const [
          AssistantApiMatch(
            userId: 10,
            name: 'Adel Hamdi',
            city: 'Beja',
            budget: 350,
            score: 84,
            reason: 'ok',
            adviceStatus: 'recommended',
            adviceText: 'ok',
            confidenceStatus: 'high',
            confidenceLabel: 'high',
            averageRating: 4.6,
            reviewsCount: 7,
          ),
        ]),
      ]),
    );
    await provider.sendMessage('profle adel hamdi');
    expect(provider.messages.last.intent, 'profile_insight');
    expect(provider.messages.last.text, contains('Adel Hamdi'));
    expect(provider.messages.last.text, isNot(contains('je ne connais pas')));
  });

  test('profile lookup ignores filler words in french query', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const [
          AssistantApiMatch(
            userId: 10,
            name: 'Adel Hamdi',
            city: 'Beja',
            budget: 350,
            score: 84,
            reason: 'ok',
            adviceStatus: 'recommended',
            adviceText: 'ok',
            confidenceStatus: 'high',
            confidenceLabel: 'high',
            averageRating: 4.6,
            reviewsCount: 7,
          ),
        ]),
      ]),
    );
    await provider.sendMessage('donne moi profile adel hamdi');
    expect(provider.messages.last.intent, 'profile_insight');
    expect(provider.messages.last.text, contains('Adel Hamdi'));
  });

  test('profile lookup tolerates partial backend name for full user query', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([
        _resultWithMatches(const [
          AssistantApiMatch(
            userId: 10,
            name: 'Adel',
            city: 'Beja',
            budget: 350,
            score: 84,
            reason: 'ok',
            adviceStatus: 'recommended',
            adviceText: 'ok',
            confidenceStatus: 'high',
            confidenceLabel: 'high',
            averageRating: 4.6,
            reviewsCount: 7,
          ),
        ]),
      ]),
    );
    await provider.sendMessage('profile adel hamdi');
    expect(provider.messages.last.intent, 'profile_insight');
    expect(provider.messages.last.text, contains('Adel'));
  });

  test('unknown person lookup currently falls back to scope guard', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('a3tini ma3loumet 3la Inconnu');
    expect(provider.messages.last.intent, 'scope_guard');
  });

  test('owner-name query currently routes to roommate follow-up flow', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Owner Sami',
          city: 'Tunis',
          facilities: const ['wifi'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('شنوة تعرف على owner Sami?');
    expect(provider.messages.last.intent, 'AFTER_MATCH_FOUND_SHOW');
  });

  test('multiple same name query currently falls back to scope guard', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Ahmed',
          city: 'Tunis',
          facilities: const ['wifi'],
        ),
        _propertyWith(
          id: 2,
          name: 'Ahmed Residence',
          city: 'Sfax',
          facilities: const ['parking'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('a3tini ma3loumet 3la Ahmed');
    expect(provider.messages.last.intent, 'scope_guard');
  });

  test('binome opinion query routes to decision_help without invented private info', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Roudeina',
          city: 'Tunis',
          facilities: const [],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('شنوة رايك في Roudeina binome?');
    expect(provider.messages.last.intent, 'decision_help');
    expect(provider.messages.last.text, isNot(contains('100%')));
    expect(provider.messages.last.text, isNot(contains('معلومات شخصية')));
  });

  test('decision help uses visible app data only', () async {
    final gemini = _FakeGeminiAssistantService(
      adviceResponse: 'AI advice: based on score and filters.',
    );
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Studio A',
          city: 'Jendouba',
          facilities: const ['wifi', 'parking'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
      geminiAssistantService: gemini,
    );
    await provider.sendMessage('nheb logement feha wifi parking fi jendouba');
    await provider.sendMessage('شنوة رايك؟');
    expect(provider.messages.last.intent, 'decision_help');
    expect(provider.messages.last.text, contains('AI advice'));
    expect(gemini.adviceCalls, 1);
  });

  test('message owner calls gemini', () async {
    final gemini = _FakeGeminiAssistantService(
      ownerResponse: 'AI owner message',
    );
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
      geminiAssistantService: gemini,
    );
    await provider.sendMessage('ktibli message lel owner');
    expect(provider.messages.last.intent, 'communication_draft');
    expect(provider.messages.last.text, contains('AI owner message'));
    expect(gemini.ownerCalls, 1);
  });

  test('search does not call gemini', () async {
    final gemini = _FakeGeminiAssistantService();
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Studio A',
          city: 'Jendouba',
          facilities: const ['wifi'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
      geminiAssistantService: gemini,
    );
    await provider.sendMessage('nheb logement feha wifi fi jendouba');
    expect(gemini.adviceCalls, 0);
    expect(gemini.ownerCalls, 0);
    expect(gemini.binomeCalls, 0);
  });

  test('weather-city redirect does not call gemini', () async {
    final gemini = _FakeGeminiAssistantService();
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
      geminiAssistantService: gemini,
    );
    await provider.sendMessage('ta9s fi Jendouba');
    expect(provider.messages.last.intent, 'search_logements');
    expect(gemini.adviceCalls, 0);
    expect(gemini.ownerCalls, 0);
    expect(gemini.binomeCalls, 0);
  });

  test('fallback works if gemini fails/empty', () async {
    final gemini = _FakeGeminiAssistantService(adviceResponse: null);
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Studio A',
          city: 'Jendouba',
          facilities: const ['wifi', 'parking'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
      geminiAssistantService: gemini,
    );
    await provider.sendMessage('nheb logement feha wifi fi jendouba');
    await provider.sendMessage('3lech?');
    expect(provider.messages.last.intent, 'decision_help');
    expect(provider.messages.last.text, isNotEmpty);
  });

  test('after logement results, 3lech returns advice using last context', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(
          id: 1,
          name: 'Studio A',
          city: 'Jendouba',
          facilities: const ['wifi', 'parking'],
        ),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );

    await provider.sendMessage('nheb logement feha wifi fi jendouba');
    await provider.sendMessage('3lech?');
    expect(provider.messages.last.intent, 'decision_help');
    expect(provider.messages.last.text, anyOf(contains('WIFI'), contains('Parking'), contains('charges')));
  });

  test('after multiple logement results, anehi 5ir compares top results', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(id: 1, name: 'A', city: 'Kef', facilities: const ['wifi', 'parking']),
        _propertyWith(id: 2, name: 'B', city: 'Kef', facilities: const ['wifi']),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('logement fi kef wifi parking');
    await provider.sendMessage('anehi 5ir?');
    expect(provider.messages.last.intent, 'decision_help');
    expect(provider.messages.last.text, anyOf(contains('score'), contains('a3la'), contains('meilleur')));
  });

  test('bech tansa7ni uses last result context', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(id: 1, name: 'A', city: 'Kef', facilities: const ['wifi']),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('nheb logement fi kef feha wifi');
    await provider.sendMessage('bech tansa7ni?');
    expect(provider.messages.last.intent, 'decision_help');
    expect(
      provider.messages.last.text,
      anyOf(contains('score'), contains('na9sou'), contains('charges'), contains('contrat')),
    );
  });

  test('without context follow-up asks clarification', () async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('3lech?');
    expect(provider.messages.last.intent, 'decision_help');
    expect(
      provider.messages.last.text,
      anyOf(contains('envoie-moi'), contains('ab3athli'), contains('ابعثلي')),
    );
  });

  test('follow-up style uses lastResponseStyle from context', () async {
    final provider = AssistantProvider(
      properties: [
        _propertyWith(id: 1, name: 'A', city: 'Kef', facilities: const ['wifi']),
      ],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService([_resultWithMatches(const [])]),
    );
    await provider.sendMessage('nheb logement fi kef feha wifi');
    await provider.sendMessage('pourquoi?');
    expect(provider.messages.last.intent, 'decision_help');
    expect(provider.messages.last.language, AssistantUiLanguage.tunisianLatin);
  });
}
