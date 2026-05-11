import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartstay/model/profile/domain/entities/account_profile.dart';
import 'package:smartstay/services/assistant/assistant_api_service.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/views/assistant/provider/assistant_provider.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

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

Property _property() => Property(
      id: 'p1',
      logementId: 1,
      nom: 'Studio',
      type: 'studio',
      lieu: 'Tunis',
      prix: 500,
      note: 4.2,
      imageUrl: '',
      description: 'desc',
      distance: '1.2km',
      facilities: const [],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  AssistantProvider buildProvider({
    Future<AccountProfile> Function()? fetchMyProfile,
  }) => AssistantProvider(
        properties: [_property()],
        activeFilter: const PropertyFilter(),
        memoryStore: AssistantMemoryStore(),
        fetchMyProfile: fetchMyProfile,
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

  test('out-of-scope French localized', () async {
    final provider = buildProvider();
    await provider.sendMessage('quelle recette spaghetti?');
    expect(provider.messages.last.intent, 'scope_guard');
    expect(provider.messages.last.text, contains('hors'));
  });

  test('out-of-scope Tunisian localized', () async {
    final provider = buildProvider();
    await provider.sendMessage('chkoon rbe7 match lyoum?');
    expect(provider.messages.last.intent, AssistantProvider.outOfScopeIntent);
    expect(provider.messages.last.text, anyOf(contains('domaine'), contains('specialisé')));
  });

  test('mixed weather query with city is redirected to housing search', () async {
    final provider = buildProvider();
    await provider.sendMessage('chnowa weather fi Tunis?');
    expect(provider.messages.last.intent, 'search_logements');
    expect(provider.messages.last.text, contains('logement'));
  });

  test('greeting French redirects to app help', () async {
    final provider = buildProvider();
    await provider.sendMessage('salut');
    expect(provider.messages.last.intent, AssistantProvider.greetingIntent);
    expect(provider.messages.last.text, contains('logement'));
  });

  test('greeting Tunisian redirects to app help', () async {
    final provider = buildProvider();
    await provider.sendMessage('ahla');
    expect(provider.messages.last.intent, AssistantProvider.greetingIntent);
    expect(provider.messages.last.text, anyOf(contains('Aaslema'), contains('logement')));
  });

  test('short greeting slt is handled as small talk', () async {
    final provider = buildProvider();
    await provider.sendMessage('slt');
    expect(provider.messages.last.intent, AssistantProvider.greetingIntent);
    expect(provider.messages.last.text.toLowerCase(), contains('comment'));
  });

  test('cv message gets polite wellbeing response', () async {
    final provider = buildProvider();
    await provider.sendMessage('cv');
    expect(provider.messages.last.intent, AssistantProvider.greetingIntent);
    expect(provider.messages.last.text.toLowerCase(), anyOf(contains('merci'), contains('hamdllah')));
  });

  test('unrelated question does not return logement recommendations', () async {
    final provider = buildProvider();
    await provider.sendMessage('math exercice 2+2');
    expect(provider.messages.last.intent, AssistantProvider.outOfScopeIntent);
    expect(provider.messages.last.recommendations, isEmpty);
  });

  test('housing question is not classified as out-of-scope', () async {
    final provider = buildProvider();
    await provider.sendMessage('je cherche logement fi Tunis budget 500');
    expect(provider.messages.last.intent, isNot(AssistantProvider.outOfScopeIntent));
  });

  test('ambiguous follow-up keeps previous context', () async {
    final provider = buildProvider();
    await provider.sendMessage('nheb logement fi tunis');
    await provider.sendMessage('3lech?');
    expect(provider.messages.last.intent, isNot(AssistantProvider.outOfScopeIntent));
  });

  test('assistant asks for fac if missing on proximity request', () async {
    final provider = buildProvider(
      fetchMyProfile: () async => const AccountProfile(
        id: 1,
        email: 'student@test.com',
        role: 'student',
        displayName: 'Test Student',
      ),
    );
    await provider.sendMessage('n7eb logement 9rib lel fac');
    expect(provider.messages.last.intent, 'clarify_university');
    expect(provider.messages.last.text, contains('fac'));
  });
}
