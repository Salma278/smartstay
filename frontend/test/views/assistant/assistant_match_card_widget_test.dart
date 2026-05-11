// utilisée pour afficher chaque résultat de matching de façon claire, réutilisable et testable.
//améliore l’expérience utilisateur, simplifie la maintenance du code et rend les tests widget plus fiables
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartstay/services/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/views/assistant/assistant_page.dart';
import 'package:smartstay/views/assistant/provider/assistant_provider.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';
//on utilise fake service pour tester frontend sans dépendre vrai back 
//test stable,rapide,Scénarios contrôlés
class _FakeAssistantApiService extends AssistantApiService {
  _FakeAssistantApiService(this._result);

  final AssistantApiResult _result;

  @override
  Future<AssistantApiResult> sendMessage(
    String message, {
    String? sessionId,
    int? logementId,
    Map<String, dynamic>? entities,
    bool confirmBooking = false,
    bool confirmAction = false,
  }) async {
    return _result;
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

Property _propertyWithFacilities() {
  return Property(
    id: 'p2',
    logementId: 2,
    nom: 'Studio Filtre',
    type: 'studio',
    lieu: 'Jendouba',
    prix: 450,
    note: 4.2,
    imageUrl: '',
    description: 'desc',
    distance: '1.2km',
    facilities: const ['wifi', 'parking'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('match card shows strict colocation layout with score, status and compact reason', (tester) async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService(
        const AssistantApiResult(
          answer: 'Voici des profils compatibles',
          intent: 'AFTER_MATCH_FOUND_SHOW',
          action: null,
          entities: {},
          requiresConfirmation: false,
          options: [],
          recommendations: [],
          matches: [
            AssistantApiMatch(
              userId: 11,
              name: 'Sarra',
              city: 'Tunis',
              budget: 300,
              score: 65,
              roommateMatchScore: 78,
              matchedCriteria: ['Tunis', 'Non fumeur'],
              missingCriteria: ['Heures calmes'],
              reason:
                  'Même ville, budget proche, même lifestyle, préférence genre compatible.',
              adviceStatus: 'caution',
              adviceText: 'تنجم تمشي، أما ناقشو التفاصيل قبل ⚠️',
              confidenceStatus: 'medium',
              confidenceLabel: '👍 Confiance moyenne',
              averageRating: 4.6,
              reviewsCount: 12,
            ),
          ],
          profiles: [],
        ),
      ),
    );

    await provider.initialize();
    await provider.sendMessage('coloc');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('78%'), findsOneWidget);
    expect(find.textContaining('Tunis'), findsOneWidget);
    expect(find.text('⚠️ À discuter'), findsOneWidget);
    expect(
      find.textContaining('Score = ville(30) + budget(25) + lifestyle(20) + genre(15) + fumeur(10)'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Compatible avec toi à 78%'),
      findsOneWidget,
    );
  });

  testWidgets('recommendation card shows filter match score and chips', (tester) async {
    final provider = AssistantProvider(
      properties: [_propertyWithFacilities()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService(
        const AssistantApiResult(
          answer: 'ok',
          intent: 'general',
          action: null,
          entities: {},
          requiresConfirmation: false,
          options: [],
          recommendations: [],
          matches: [],
          profiles: [],
        ),
      ),
    );

    await provider.initialize();
    await provider.sendMessage('logement a Jendouba wifi parking climatisation');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Match filtres:'), findsWidgets);
    expect(find.text('WIFI'), findsOneWidget);
    expect(find.text('Parking'), findsOneWidget);
    expect(find.textContaining('Manque: Climatisation'), findsOneWidget);
  });

  testWidgets('ui labels switch to tunisian latin when user writes latin tunisian', (tester) async {
    final provider = AssistantProvider(
      properties: [_propertyWithFacilities()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService(
        const AssistantApiResult(
          answer: 'ok',
          intent: 'general',
          action: null,
          entities: {},
          requiresConfirmation: false,
          options: [],
          recommendations: [],
          matches: [],
          profiles: [],
        ),
      ),
    );

    await provider.initialize();
    await provider.sendMessage('dar feha wifi parking climatisation');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Match filtres:'), findsWidgets);
    expect(find.textContaining('Na9es: Climatisation'), findsOneWidget);
  });

  testWidgets('ui labels switch to tunisian arabic when user writes arabic script', (tester) async {
    final provider = AssistantProvider(
      properties: [_propertyWithFacilities()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService(
        const AssistantApiResult(
          answer: 'ok',
          intent: 'general',
          action: null,
          entities: {},
          requiresConfirmation: false,
          options: [],
          recommendations: [],
          matches: [],
          profiles: [],
        ),
      ),
    );

    await provider.initialize();
    await provider.sendMessage('نحب دار فيها wifi parking climatisation');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('نسبة التطابق:'), findsWidgets);
    expect(find.textContaining('ناقص: Climatisation'), findsOneWidget);
  });

  testWidgets('tapping "Pas utile" opens feedback reason sheet', (tester) async {
    final provider = AssistantProvider(
      properties: [_propertyWithFacilities()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService(
        const AssistantApiResult(
          answer: 'ok',
          intent: 'general',
          action: null,
          entities: {},
          requiresConfirmation: false,
          options: [],
          recommendations: [],
          matches: [],
          profiles: [],
        ),
      ),
    );

    await provider.initialize();
    await provider.sendMessage('logement a jendouba wifi parking');

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pas utile').first);
    await tester.pumpAndSettle();

    expect(find.text('Pourquoi ce n’est pas utile ?'), findsOneWidget);
    expect(find.text('Distance pas correcte'), findsOneWidget);
  });

  testWidgets('feedback action confirmation card appears after budget reason', (tester) async {
    final provider = AssistantProvider(
      properties: [_propertyWithFacilities()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService(
        const AssistantApiResult(
          answer: 'ok',
          intent: 'general',
          action: null,
          entities: {},
          requiresConfirmation: false,
          options: [],
          recommendations: [],
          matches: [],
          profiles: [],
        ),
      ),
    );

    await provider.initialize();
    await provider.sendMessage('logement a jendouba wifi parking');
    final assistantMessage = provider.messages.lastWhere((m) => m.isAssistant);
    provider.setMessageFeedback(
      timestamp: assistantMessage.timestamp,
      isHelpful: false,
      reason: 'Budget pas respecté',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Appliquer: budget +50dt ?'), findsOneWidget);
    expect(find.text('Oui'), findsWidgets);
    expect(find.text('Non'), findsWidgets);
  });

  testWidgets('debug analytics card appears when debug mode is toggled', (tester) async {
    final provider = AssistantProvider(
      properties: [_property()],
      activeFilter: const PropertyFilter(),
      memoryStore: AssistantMemoryStore(),
      apiService: _FakeAssistantApiService(
        const AssistantApiResult(
          answer: 'ok',
          intent: 'general',
          action: null,
          entities: {},
          requiresConfirmation: false,
          options: [],
          recommendations: [],
          matches: [],
          profiles: [],
        ),
      ),
    );

    await provider.initialize();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: AssistantPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('DEBUG Analytics'), findsNothing);
    await tester.tap(find.byIcon(Icons.bug_report_outlined));
    await tester.pumpAndSettle();
    expect(find.text('DEBUG Analytics'), findsOneWidget);
  });
}
