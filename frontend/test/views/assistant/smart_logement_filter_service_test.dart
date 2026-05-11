import 'package:flutter_test/flutter_test.dart';
import 'package:smartstay/views/assistant/filter_synonyms_config.dart';
import 'package:smartstay/services/assistant/smart_logement_filter_service.dart';
import 'package:smartstay/views/home/property.dart';

Property _property({
  required int id,
  required String name,
  required List<String> facilities,
  String type = 'studio',
  String city = 'Jendouba',
  int price = 450,
  List<String> rules = const [],
  double? campusDistanceKm,
}) {
  return Property(
    id: 'p$id',
    logementId: id,
    nom: name,
    type: type,
    lieu: city,
    prix: price,
    note: 4.2,
    imageUrl: '',
    description: 'desc',
    distance: '1.2km',
    facilities: facilities,
    rules: rules,
    campusDistanceKm: campusDistanceKm,
  );
}

void main() {
  test('1) je veux logement avec parking => French confirmation', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'je veux logement avec parking',
      properties: [_property(id: 1, name: 'A', facilities: const ['parking'])],
    );

    expect(result.language, AssistantReplyLanguage.french);
    expect(
      result.message,
      contains('J’ai compris 👌 Je cherche un logement avec : Parking.'),
    );
    expect(result.message, isNot(contains('Fhemtek')));
  });

  test('2) jwbni en francais nheb logement feha parking => French + Parking', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'jwbni en francais nheb logement feha parking',
      properties: [_property(id: 1, name: 'A', facilities: const ['parking'])],
    );

    expect(result.language, AssistantReplyLanguage.french);
    expect(
      result.message,
      contains('J’ai compris 👌 Je cherche un logement avec : Parking.'),
    );
  });

  test('3) nheb logement feha parking => Tunisian Latin confirmation', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'nheb logement feha parking',
      properties: [_property(id: 1, name: 'A', facilities: const ['parking'])],
    );

    expect(result.language, AssistantReplyLanguage.tunisianLatin);
    expect(
      result.message,
      contains('Fhemtek 👌 Nlawjlek 3la logement fih: Parking.'),
    );
  });

  test('4) logement à kef avec parking => only Kef results (no other cities)', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement à kef avec parking',
      properties: [
        _property(id: 1, name: 'Kef match', city: 'Kef', facilities: const ['parking']),
        _property(id: 2, name: 'Redeyef', city: 'Redeyef', facilities: const ['parking']),
        _property(id: 3, name: 'Sfax', city: 'Sfax', facilities: const ['parking']),
        _property(id: 4, name: 'Jendouba', city: 'Jendouba', facilities: const ['parking']),
      ],
    );

    expect(result.handled, isTrue);
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.every((r) => r.property.lieu == 'Kef'), isTrue);
  });

  test('city only "kef" => vague, no direct search results', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'kef',
      properties: [
        _property(id: 1, name: 'Kef A', city: 'Kef', facilities: const ['parking']),
        _property(id: 2, name: 'Sfax A', city: 'Sfax', facilities: const ['parking']),
      ],
    );
    expect(result.handled, isTrue);
    expect(result.recommendations, isEmpty);
    expect(result.message, contains('Kef'));
  });

  test('filter only "parking" => vague, no direct search results', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'parking',
      properties: [
        _property(id: 1, name: 'Kef A', city: 'Kef', facilities: const ['parking']),
      ],
    );
    expect(result.handled, isTrue);
    expect(result.recommendations, isEmpty);
  });

  test('logement fi jendouba feha wifi => only Jendouba', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement fi jendouba feha wifi',
      properties: [
        _property(id: 1, name: 'Jendouba A', city: 'Jendouba', facilities: const ['wifi']),
        _property(id: 2, name: 'Kef A', city: 'Kef', facilities: const ['wifi']),
        _property(id: 3, name: 'Sfax A', city: 'Sfax', facilities: const ['wifi']),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.every((r) => r.property.lieu == 'Jendouba'), isTrue);
  });

  test('globalScore and budget/location scores exist', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement fi kef b 400dt feha wifi',
      properties: [
        _property(id: 1, name: 'A', city: 'Kef', facilities: const ['wifi'], price: 390),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    final first = result.recommendations.first;
    expect(first.globalScore, isNotNull);
    expect(first.budgetMatchScore, isNotNull);
    expect(first.locationMatchScore, anyOf(isNull, isA<int>()));
  });

  test('budget scoring applies tiers', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement fi kef budget 400 wifi',
      properties: [
        _property(id: 1, name: 'A', city: 'Kef', facilities: const ['wifi'], price: 390),
        _property(id: 2, name: 'B', city: 'Kef', facilities: const ['wifi'], price: 430),
        _property(id: 3, name: 'C', city: 'Kef', facilities: const ['wifi'], price: 520),
      ],
    );
    final byName = {for (final r in result.recommendations) r.property.nom: r};
    expect(byName['A']!.budgetMatchScore, 100);
    expect(byName['B']!.budgetMatchScore, 70);
    expect(byName['C']!.budgetMatchScore, 30);
  });

  test('budget range between X and Y scores inside range best', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement fi kef entre 350 et 450 wifi',
      properties: [
        _property(id: 1, name: 'A', city: 'Kef', facilities: const ['wifi'], price: 340),
        _property(id: 2, name: 'B', city: 'Kef', facilities: const ['wifi'], price: 400),
        _property(id: 3, name: 'C', city: 'Kef', facilities: const ['wifi'], price: 490),
      ],
    );
    final byName = {for (final r in result.recommendations) r.property.nom: r};
    expect(byName['B']!.budgetMatchScore, 100);
    expect(byName['A']!.budgetMatchScore, anyOf(70, 30));
    expect(byName['C']!.budgetMatchScore, anyOf(70, 30));
  });

  test('budget max pattern is parsed', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement fi kef max 400 wifi',
      properties: [
        _property(id: 1, name: 'A', city: 'Kef', facilities: const ['wifi'], price: 390),
        _property(id: 2, name: 'B', city: 'Kef', facilities: const ['wifi'], price: 430),
      ],
    );
    final byName = {for (final r in result.recommendations) r.property.nom: r};
    expect(byName['A']!.budgetMatchScore, 100);
    expect(byName['B']!.budgetMatchScore, 70);
  });

  test('sorting prioritizes best global score first', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement fi kef budget 400 wifi parking',
      properties: [
        _property(id: 1, name: 'Top', city: 'Kef', facilities: const ['wifi', 'parking'], price: 390),
        _property(id: 2, name: 'Mid', city: 'Kef', facilities: const ['wifi'], price: 395),
        _property(id: 3, name: 'Low', city: 'Kef', facilities: const [], price: 520),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.first.property.nom, 'Top');
  });

  test('dar feha parking returns tunisian latin response only', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'dar feha parking',
      properties: [_property(id: 1, name: 'A', facilities: const ['parking'])],
    );
    expect(result.language, AssistantReplyLanguage.tunisianLatin);
    expect(result.message, contains('Fhemtek'));
    expect(result.message, isNot(contains('Je cherche')));
  });

  test('je cherche logement avec parking returns french response only', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'je cherche logement avec parking',
      properties: [_property(id: 1, name: 'A', facilities: const ['parking'])],
    );
    expect(result.language, AssistantReplyLanguage.french);
    expect(result.message, contains('J’ai compris'));
    expect(result.message, isNot(contains('فهمتك')));
  });

  test('mixed input prefers tunisian latin', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'nheb logement avec parking',
      properties: [_property(id: 1, name: 'A', facilities: const ['parking'])],
    );
    expect(result.language, AssistantReplyLanguage.tunisianLatin);
    expect(result.message, contains('Fhemtek'));
  });

  test('arabic script input returns tunisian arabic script response', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'نحب دار فيها parking',
      properties: [_property(id: 1, name: 'A', facilities: const ['parking'])],
    );
    expect(result.language, AssistantReplyLanguage.tunisianArabic);
    expect(result.message, contains('فهمتك'));
  });

  test('language detection french', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'je veux logement avec wifi',
      properties: [_property(id: 1, name: 'A', facilities: const ['wifi'])],
    );
    expect(result.language, AssistantReplyLanguage.french);
    expect(result.message, contains('J’ai compris'));
  });

  test('language detection tunisian latin', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'nheb logement feha wifi',
      properties: [_property(id: 1, name: 'A', facilities: const ['wifi'])],
    );
    expect(result.language, AssistantReplyLanguage.tunisianLatin);
    expect(result.message, contains('Fhemtek'));
  });

  test('language detection tunisian arabic script', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'نحب دار فيها parking',
      properties: [_property(id: 1, name: 'A', facilities: const ['parking'])],
    );
    expect(result.language, AssistantReplyLanguage.tunisianArabic);
    expect(result.message, contains('فهمتك'));
  });

  test('synonym maps to canonical filter', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement avec internet et garage a Jendouba',
      properties: [
        _property(id: 1, name: 'A', facilities: const ['wifi', 'parking']),
      ],
    );

    expect(result.handled, isTrue);
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.first.matchedFilters, contains('WIFI'));
    expect(result.recommendations.first.matchedFilters, contains('Parking'));
  });

  test('arabic tunisian synonyms work', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'نحب logement في jendouba فيه انترنت وباركينغ ومكيف',
      properties: [
        _property(
          id: 1,
          name: 'A',
          facilities: const ['wifi', 'parking', 'climatisation'],
        ),
      ],
    );

    expect(result.handled, isTrue);
    expect(result.recommendations.first.filterMatchScore, 100);
    expect(
      result.recommendations.first.matchedFilters,
      containsAll(<String>['WIFI', 'Parking', 'Climatisation']),
    );
  });

  test('new synonym can be added via config without changing matching logic', () {
    final service = SmartLogementFilterService(
      synonymsConfig: const [
        FilterSynonymDefinition(
          canonicalName: 'Climatisation',
          type: FilterType.equipement,
          synonyms: ['airco'],
        ),
      ],
    );
    final result = service.handle(
      text: 'logement airco a Jendouba',
      properties: [
        _property(id: 1, name: 'A', facilities: const ['climatisation']),
      ],
    );

    expect(result.handled, isTrue);
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.first.matchedFilters, contains('Climatisation'));
  });

  test('casual message detects Parking + Climatisation', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'nheb dar feha parking w climatiseur',
      properties: [
        _property(
          id: 1,
          name: 'A',
          facilities: const ['parking', 'climatisation'],
        ),
      ],
    );
    expect(result.recommendations.first.matchedFilters, contains('Parking'));
    expect(result.recommendations.first.matchedFilters, contains('Climatisation'));
  });

  test('casual message detects WIFI', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement feha wifi',
      properties: [_property(id: 1, name: 'A', facilities: const ['wifi'])],
    );
    expect(result.recommendations.first.matchedFilters, contains('WIFI'));
  });

  test('casual message detects WIFI + Climatisation', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'nheb studio fih internet w clim',
      properties: [
        _property(
          id: 1,
          name: 'A',
          facilities: const ['wifi', 'climatisation'],
        ),
      ],
    );
    expect(
      result.recommendations.first.matchedFilters,
      containsAll(<String>['WIFI', 'Climatisation']),
    );
  });

  test('casual message detects Meuble + Balcon', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'dar meublée b balcon',
      properties: [
        _property(id: 1, name: 'A', facilities: const ['meuble', 'balcon']),
      ],
    );
    expect(
      result.recommendations.first.matchedFilters,
      containsAll(<String>['Meuble', 'Balcon']),
    );
  });

  test('casual message detects Machine a laver', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'appartement fih machine laver',
      properties: [
        _property(
          id: 1,
          name: 'A',
          type: 'appartement',
          facilities: const ['machine a laver'],
        ),
      ],
    );
    expect(
      result.recommendations.first.matchedFilters,
      contains('Machine a laver'),
    );
  });

  test('does not produce awkward mixed short reason when no filter matched', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'dar feha parking climatisation',
      properties: [_property(id: 1, name: 'A', facilities: const ['wifi'])],
    );
    expect(result.recommendations, isNotEmpty);
    expect(
      result.recommendations.first.shortReason,
      anyOf(
        equals('ما فيه حتى فلتر مطابق.'),
        equals('Ma fih hata filtre matchi.'),
        equals('Aucun filtre correspondant.'),
      ),
    );
    expect(result.recommendations.first.shortReason, isNot(contains('Aucun filtre disponibles, manque')));
  });

  test('logement query excludes colocation type', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'je veux logement a jendouba',
      properties: [
        _property(id: 1, name: 'Studio A', type: 'studio', city: 'Jendouba', facilities: const []),
        _property(
          id: 2,
          name: 'Coloc B',
          type: 'colocation',
          city: 'Jendouba',
          facilities: const [],
        ),
      ],
    );

    expect(result.recommendations, isNotEmpty);
    expect(
      result.recommendations.any(
        (r) => r.property.type.toLowerCase().contains('colocation'),
      ),
      isFalse,
    );
  });

  test('colocation query returns only colocation type', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'je veux colocation a jendouba',
      properties: [
        _property(id: 1, name: 'Studio A', type: 'studio', city: 'Jendouba', facilities: const []),
        _property(
          id: 2,
          name: 'Coloc B',
          type: 'colocation',
          city: 'Jendouba',
          facilities: const [],
        ),
      ],
    );

    expect(result.recommendations, isNotEmpty);
    expect(
      result.recommendations.every(
        (r) => r.property.type.toLowerCase().contains('colocation'),
      ),
      isTrue,
    );
  });

  test('city typo jenduba resolves to Jendouba', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement a jenduba',
      properties: [
        _property(id: 1, name: 'Jendouba A', city: 'Jendouba', facilities: const ['wifi']),
        _property(id: 2, name: 'Sfax A', city: 'Sfax', facilities: const ['wifi']),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.every((r) => r.property.lieu == 'Jendouba'), isTrue);
  });

  test('studio query returns only studio type', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'je veux studio a jendouba',
      properties: [
        _property(id: 1, name: 'Studio A', type: 'studio', city: 'Jendouba', facilities: const []),
        _property(
          id: 2,
          name: 'Appart B',
          type: 'appartement',
          city: 'Jendouba',
          facilities: const [],
        ),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    expect(
      result.recommendations.every((r) => r.property.type.toLowerCase().contains('studio')),
      isTrue,
    );
  });

  test('appartement query returns only appartement type', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'appartement a jendouba',
      properties: [
        _property(id: 1, name: 'Studio A', type: 'studio', city: 'Jendouba', facilities: const []),
        _property(
          id: 2,
          name: 'Appart B',
          type: 'appartement',
          city: 'Jendouba',
          facilities: const [],
        ),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    expect(
      result.recommendations.every((r) => r.property.type.toLowerCase().contains('appartement')),
      isTrue,
    );
  });

  test('no result message suggests nearby alternatives', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'logement a jendouba wifi',
      properties: [
        _property(id: 1, name: 'A', city: 'Tunis', facilities: const ['wifi']),
        _property(id: 2, name: 'B', city: 'Kef', facilities: const ['wifi']),
      ],
    );
    expect(result.recommendations, isEmpty);
    expect(result.message, isNotNull);
    expect(result.message!, contains('villes proches'));
  });

  test('custom weights can prioritize location over budget', () {
    final service = SmartLogementFilterService(
      filterWeight: 0.2,
      budgetWeight: 0.1,
      locationWeight: 0.7,
    );
    final result = service.handle(
      text: 'logement fi kef max 450',
      properties: [
        _property(
          id: 1,
          name: 'BudgetFitFar',
          city: 'Kef',
          facilities: const [],
          price: 430,
          campusDistanceKm: 10,
        ),
        _property(
          id: 2,
          name: 'NearButOver',
          city: 'Kef',
          facilities: const [],
          price: 480,
          campusDistanceKm: 0.6,
        ),
      ],
    );
    expect(result.recommendations, isNotEmpty);
    expect(result.recommendations.first.property.nom, 'NearButOver');
  });

  test('follow-up keeps previous city and removes one filter', () {
    final service = SmartLogementFilterService();
    final properties = [
      _property(
        id: 1,
        name: 'WifiParking',
        city: 'Jendouba',
        facilities: const ['wifi', 'parking'],
      ),
      _property(
        id: 2,
        name: 'OnlyWifi',
        city: 'Jendouba',
        facilities: const ['wifi'],
      ),
    ];

    final first = service.handle(
      text: 'logement a jendouba wifi parking',
      properties: properties,
    );
    expect(first.recommendations, isNotEmpty);
    expect(first.recommendations.first.property.nom, 'WifiParking');

    final second = service.handle(
      text: 'ok enleve parking',
      properties: properties,
    );
    expect(second.recommendations, isNotEmpty);
    expect(
      second.recommendations.any((r) => r.property.nom == 'OnlyWifi'),
      isTrue,
    );
  });

  test('proximity synonym "qarib" is understood', () {
    final service = SmartLogementFilterService();
    final result = service.handle(
      text: 'nheb logement qarib lel fac fi jendouba',
      properties: [
        _property(id: 1, name: 'A', city: 'Jendouba', facilities: const ['wifi']),
      ],
    );
    expect(result.handled, isTrue);
    expect(result.message, isNotNull);
    expect(result.message!.toLowerCase(), contains('distance'));
  });
}
