/*
 * TUN (Assistant Frontend):
 * - Filtrage intelligent logements selon critères extraits.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

import 'package:smartstay/views/assistant/assistant_engine.dart';
import 'package:smartstay/services/assistant/distance_service.dart';
import 'package:smartstay/views/assistant/filter_synonyms_config.dart';
import 'package:smartstay/views/home/property.dart';

enum AssistantReplyLanguage { tunisianArabic, tunisianLatin, french }

class _BudgetCriteria {
  const _BudgetCriteria({this.min, this.max});

  final int? min;
  final int? max;
}

class _SearchCriteriaSnapshot {
  const _SearchCriteriaSnapshot({
    this.city,
    this.budget,
    this.filters = const [],
    this.types = const [],
  });

  final String? city;
  final _BudgetCriteria? budget;
  final List<String> filters;
  final List<String> types;
}

class SmartLogementFilterResponse {
  const SmartLogementFilterResponse({
    required this.handled,
    required this.language,
    this.message,
    this.recommendations = const [],
  });

  final bool handled;
  final AssistantReplyLanguage language;
  final String? message;
  final List<AssistantRecommendation> recommendations;
}

class SmartLogementFilterService {
  SmartLogementFilterService({
    List<FilterSynonymDefinition> synonymsConfig = defaultFilterSynonymsConfig,
    DistanceService distanceService = const DistanceService(),
    this.filterWeight = 0.5,
    this.budgetWeight = 0.3,
    this.locationWeight = 0.2,
  }) : _synonymsConfig = synonymsConfig,
       _distanceService = distanceService;

  final List<FilterSynonymDefinition> _synonymsConfig;
  final DistanceService _distanceService;
  _SearchCriteriaSnapshot? _lastCriteria;
  final double filterWeight;
  final double budgetWeight;
  final double locationWeight;
  static const Map<String, String> _cityAliases = {
    'kef': 'Kef',
    'le kef': 'Kef',
    'el kef': 'Kef',
    'jendouba': 'Jendouba',
    'jenduba': 'Jendouba',
    'jandouba': 'Jendouba',
    'janduba': 'Jendouba',
    'sfax': 'Sfax',
    'sousse': 'Sousse',
    'soussa': 'Sousse',
    'tunis': 'Tunis',
    'tunis ville': 'Tunis',
    'siliana': 'Siliana',
    'beja': 'Beja',
    'béja': 'Beja',
    'baja': 'Beja',
    'ariana': 'Ariana',
    'manouba': 'Manouba',
    'monastir': 'Monastir',
    'nabeul': 'Nabeul',
    'bizerte': 'Bizerte',
  };

  SmartLogementFilterResponse handle({
    required String text,
    required List<Property> properties,
    (double, double)? userUniversityCoords,
  }) {
    final normalized = _normalize(text);
    final language = _detectResponseStyle(text);
    final lower = _removeLanguageOverride(normalized);
    if (_isBookingOrCancelCommand(lower)) {
      return SmartLogementFilterResponse(handled: false, language: language);
    }

    var requestedCity = _extractRequestedCity(lower, properties);
    var budgetCriteria = _extractBudgetCriteria(lower);
    var requestedFilters = _extractSupportedFilters(lower);
    var requestedTypes = _extractRequestedPropertyTypes(lower);
    _applyFollowUpCriteriaMemory(
      lower: lower,
      requestedCity: () => requestedCity,
      setRequestedCity: (v) => requestedCity = v,
      budgetCriteria: () => budgetCriteria,
      setBudgetCriteria: (v) => budgetCriteria = v,
      requestedFilters: requestedFilters,
      requestedTypes: requestedTypes,
    );
    final isCriteriaFollowUp = _isCriteriaFollowUp(lower);
    final proximityIntent = _isProximityIntent(lower);
    final maxDistanceKm = _extractMaxDistanceKm(lower);
    final universityCoords = userUniversityCoords;
    final wantsColocationType = _wantsColocationType(lower);
    final hasGenericLogementKeyword = _hasGenericLogementKeyword(lower);
    final unsupported = _extractUnsupportedFilters(lower);
    final looksLikeLogementQuery = _looksLikeLogementQuery(lower);

    if (unsupported.isNotEmpty) {
      return SmartLogementFilterResponse(
        handled: true,
        language: language,
        message: language == AssistantReplyLanguage.tunisianArabic
            ? 'توا نجم نفلتر برك: Pas d\'animaux. تحب نقلب على ديار بلا حيوانات؟'
            : language == AssistantReplyLanguage.tunisianLatin
            ? 'Tawa najem nfiltri bark: Pas d\'animaux. T7eb nlawj 3la logement sans animaux?'
            : 'Actuellement, je peux filtrer seulement: Pas d\'animaux. Tu veux chercher des logements sans animaux ?',
      );
    }

    final hasHousingIntentKeyword = _hasHousingIntentKeyword(lower);

    if (!looksLikeLogementQuery &&
        requestedCity == null &&
        budgetCriteria == null &&
        requestedFilters.isEmpty) {
      return SmartLogementFilterResponse(handled: false, language: language);
    }

    if (requestedCity == null &&
        budgetCriteria == null &&
        requestedFilters.isEmpty) {
      if (wantsColocationType) {
        final colocOnly = properties.where((p) {
          final t = _normalize(p.type);
          return t.contains('colocation') || t.contains('coloc');
        }).toList()
          ..sort((a, b) {
            final sa = (a.note * 10) + (a.availableNow ? 5 : 0);
            final sb = (b.note * 10) + (b.availableNow ? 5 : 0);
            return sb.compareTo(sa);
          });
        if (colocOnly.isNotEmpty) {
          final recs = colocOnly.take(5).map((p) {
            return AssistantRecommendation(
              property: p,
              score: p.note * 20,
              reasons: const ['colocation disponible'],
              filterMatchScore: 70,
              shortReason: 'colocation disponible',
            );
          }).toList(growable: false);
          return SmartLogementFilterResponse(
            handled: true,
            language: language,
            message: language == AssistantReplyLanguage.tunisianArabic
                ? 'فهمتك 👌 هاذم colocations متوفرة توّا. إذا تحب نتيجة أدق، زيد ville أو budget.'
                : language == AssistantReplyLanguage.tunisianLatin
                ? 'Fhemtek 👌 hedhom colocations disponibles taw. Ken t7eb résultat أدق, zid ville wala budget.'
                : 'J’ai compris 👌 Voici des colocations disponibles. Si tu veux des résultats plus précis, ajoute la ville ou le budget.',
            recommendations: recs,
          );
        }
      }
      if (proximityIntent) {
        if (universityCoords == null) {
          return SmartLogementFilterResponse(
            handled: true,
            language: language,
            message: language == AssistantReplyLanguage.tunisianArabic
                ? 'باش نقترح logements قريبين للفاك بدقة، زيد fac في profil ولا اكتب اسم الجامعة + ville.'
                : language == AssistantReplyLanguage.tunisianLatin
                ? 'Bech n9tarah logements 9ribin lel fac b da9a, zid fac fil profil wala ekteb esm el fac + ville.'
                : 'Pour te proposer des logements proches de la fac avec précision, ajoute ta fac dans ton profil ou écris le nom de la fac + la ville.',
          );
        }
        return SmartLogementFilterResponse(
          handled: true,
          language: language,
          message: language == AssistantReplyLanguage.tunisianArabic
              ? 'فهمتك 👌 نجم نرتب حسب القرب من الفاك. عطيني ville ولا budget باش نبدأ البحث.'
              : language == AssistantReplyLanguage.tunisianLatin
              ? 'Fhemtek 👌 najem nرتّب hasb 9orb lel fac. 3atini ville wala budget bech نبدا l recherche.'
              : 'J’ai compris 👌 Je peux trier par proximité à ta fac. Donne-moi la ville ou le budget pour lancer la recherche.',
        );
      }
      return SmartLogementFilterResponse(
        handled: true,
        language: language,
        message: language == AssistantReplyLanguage.tunisianArabic
            ? 'وضحلي أكثر 👌 في أي ville تحب logement؟ وشنوة budget متاعك؟ تحب نزيد filtres كيما WIFI ولا Parking؟'
            : language == AssistantReplyLanguage.tunisianLatin
            ? 'Wadhahli akther 👌 fi ay ville t7eb logement? W chnowa budget mte3ek? T7eb nzid filtres kima WIFI wala Parking?'
            : 'Peux-tu preciser la ville et ton budget ? Tu peux aussi ajouter des filtres comme WIFI ou Parking.',
      );
    }

    if (!isCriteriaFollowUp &&
        !hasHousingIntentKeyword &&
        requestedCity != null &&
        budgetCriteria == null &&
        requestedFilters.isEmpty) {
      return SmartLogementFilterResponse(
        handled: true,
        language: language,
        message: language == AssistantReplyLanguage.tunisianLatin
            ? 'T7eb nlawjlek 3la logement fi $requestedCity? 9olli budget w filtres eli t7ebhom.'
            : language == AssistantReplyLanguage.tunisianArabic
            ? 'تحب نلوجلك على logement في $requestedCity؟ قولي budget والfiltres اللي تحبهم.'
            : 'Tu veux chercher un logement à $requestedCity ? Précise aussi ton budget ou les équipements souhaités.',
      );
    }

    if (!isCriteriaFollowUp &&
        !hasHousingIntentKeyword &&
        requestedCity == null &&
        budgetCriteria == null &&
        requestedFilters.isNotEmpty) {
      return SmartLogementFilterResponse(
        handled: true,
        language: language,
        message: language == AssistantReplyLanguage.tunisianLatin
            ? 'T7eb nlawjlek 3la logement b hadha lfiltre? Zid ville wala budget.'
            : language == AssistantReplyLanguage.tunisianArabic
            ? 'تحب نلوجلك على logement بهذا الفيلتر؟ زيد ville ولا budget.'
            : 'Tu veux chercher un logement avec ce filtre ? Précise aussi la ville ou le budget.',
      );
    }

    if (!isCriteriaFollowUp &&
        !hasHousingIntentKeyword &&
        requestedCity == null &&
        budgetCriteria != null &&
        requestedFilters.isEmpty) {
      return SmartLogementFilterResponse(
        handled: true,
        language: language,
        message: language == AssistantReplyLanguage.tunisianArabic
            ? 'Budget هذا للـ logement؟ وفي أي ville تحب؟'
            : language == AssistantReplyLanguage.tunisianLatin
            ? 'Budget hedha lel logement? W fi ay ville t7eb?'
            : 'Ce budget est pour le logement ? Et dans quelle ville ?',
      );
    }

    final confirmedParts = <String>[];
    if (requestedCity != null) {
      confirmedParts.add(requestedCity!);
    }
    confirmedParts.addAll(requestedTypes);
    confirmedParts.addAll(requestedFilters);
    if (budgetCriteria != null) {
      confirmedParts.add(_formatBudgetForLabel(budgetCriteria!));
    }
    final confirmation = confirmedParts.isEmpty
        ? (language == AssistantReplyLanguage.tunisianArabic
              ? 'فهمتك 👌'
              : language == AssistantReplyLanguage.tunisianLatin
              ? 'Fhemtek 👌'
              : 'J’ai compris 👌')
        : _buildSearchConfirmation(
            style: language,
            city: requestedCity,
            filters: requestedFilters,
            budgetCriteria: budgetCriteria,
            wantsColocationType: wantsColocationType,
          );

    final filteredBase = properties.where((property) {
      if (requestedCity != null) {
        if (_canonicalizeCity(property.lieu) !=
            _canonicalizeCity(requestedCity!)) {
          return false;
        }
      }
      if (requestedTypes.isNotEmpty &&
          !_propertyMatchesAnyType(property, requestedTypes)) {
        return false;
      }
      final propertyType = _normalize(property.type);
      final isColocationProperty = propertyType.contains('colocation') ||
          propertyType.contains('coloc');
      if (wantsColocationType && !isColocationProperty) {
        return false;
      }
      if (!wantsColocationType &&
          hasGenericLogementKeyword &&
          isColocationProperty) {
        return false;
      }
      return true;
    }).toList();

    final hasAnyCriteria =
        requestedCity != null ||
        budgetCriteria != null ||
        requestedFilters.isNotEmpty ||
        requestedTypes.isNotEmpty;
    if (hasAnyCriteria) {
      _lastCriteria = _SearchCriteriaSnapshot(
        city: requestedCity,
        budget: budgetCriteria,
        filters: List<String>.from(requestedFilters),
        types: List<String>.from(requestedTypes),
      );
    }

    if (proximityIntent) {
      final canComputeDistance = filteredBase.any((p) {
        if (p.campusDistanceKm != null) return true;
        return universityCoords != null && p.latitude != null && p.longitude != null;
      });
      if (!canComputeDistance) {
        return SmartLogementFilterResponse(
          handled: true,
          language: language,
          message: language == AssistantReplyLanguage.tunisianLatin
              ? 'Zid fac mte3ek fil profil bch na7sbou distance b s7i7.'
              : language == AssistantReplyLanguage.tunisianArabic
              ? 'زيد fac متاعك في profil باش نحسبو distance بصحيح.'
              : 'Ajoute ta fac dans ton profil pour calculer la distance exacte.',
        );
      }
    }

    final exact = <AssistantRecommendation>[];
    final partial = <AssistantRecommendation>[];

    for (final property in filteredBase) {
      final matchedFilters = <String>[];
      final missingFilters = <String>[];
      for (final filter in requestedFilters) {
        if (_propertyMatchesFilter(property, filter)) {
          matchedFilters.add(filter);
        } else {
          missingFilters.add(filter);
        }
      }
      final total = requestedFilters.length;
      final matchScore = total == 0
          ? 100
          : ((matchedFilters.length * 100) / total).round();
      final budgetScore = _computeBudgetScore(property.prix, budgetCriteria);
      final effectiveDistanceKm = _resolveDistanceKm(
        property: property,
        universityCoords: universityCoords,
      );
      final proximityScore = effectiveDistanceKm == null
          ? null
          : _distanceService.calculateProximityScore(effectiveDistanceKm);
      final locationScore = proximityIntent ? proximityScore : _computeLocationScore(property);
      final globalScore = _computeGlobalScore(
        filterScore: matchScore.toDouble(),
        budgetScore: budgetScore?.toDouble(),
        locationScore: locationScore?.toDouble(),
        proximityIntent: proximityIntent,
      );
      final rec = AssistantRecommendation(
        property: property,
        score: globalScore,
        reasons: <String>[
          if (matchedFilters.isNotEmpty) ...matchedFilters,
          if (budgetCriteria != null) 'dans ton budget',
          if (effectiveDistanceKm != null) 'distance fac ${effectiveDistanceKm.toStringAsFixed(1)} km',
          if (proximityIntent && effectiveDistanceKm == null)
            'distance fac non disponible (coordonnées manquantes)',
        ],
        filterMatchScore: matchScore,
        budgetMatchScore: budgetScore,
        locationMatchScore: locationScore,
        globalScore: globalScore,
        matchedFilters: matchedFilters,
        missingFilters: missingFilters,
        shortReason: _buildShortReason(
          matchedFilters,
          missingFilters,
          language,
          distanceKm: effectiveDistanceKm,
          proximityScore: proximityScore,
          includeDistanceStatus: proximityIntent,
        ),
      );
      if (missingFilters.isEmpty) {
        exact.add(rec);
      } else {
        partial.add(rec);
      }
    }

    if (exact.isNotEmpty) {
      _sortRecommendations(
        exact,
        budgetCriteria,
        proximityIntent: proximityIntent,
        universityCoords: universityCoords,
      );
      final filteredExact = _applyDistanceRadius(exact, maxDistanceKm, universityCoords, proximityIntent);
      final top = exact.take(5).toList();
      final within = filteredExact.take(5).toList();
      final show = within.isNotEmpty ? within : top;
      final hasRadiusMiss = maxDistanceKm != null && within.isEmpty;
      return SmartLogementFilterResponse(
        handled: true,
        language: language,
        message: language == AssistantReplyLanguage.tunisianArabic
            ? (proximityIntent
                ? (hasRadiusMiss
                    ? 'ما لقيتش ${wantsColocationType ? "colocation" : "logement"} في radius ${maxDistanceKm.toStringAsFixed(0)} km، هاذم الأقرب المتوفرين:\n${_buildProximityList(show)}'
                    : 'هاذم أقرب ${wantsColocationType ? "colocations" : "logements"}:\n${_buildProximityList(show)}')
                : '$confirmation\nنوريك أقرب ${wantsColocationType ? "colocations" : "logements"} حسب شروطك 👇')
            : language == AssistantReplyLanguage.tunisianLatin
            ? (proximityIntent
                ? (hasRadiusMiss
                    ? 'Ma l9itech ${wantsColocationType ? "colocation" : "logement"} fel rayon ${maxDistanceKm.toStringAsFixed(0)} km, hedhom a9reb disponibles:\n${_buildProximityList(show)}'
                    : 'Hedhom a9reb ${wantsColocationType ? "colocations" : "logements"}:\n${_buildProximityList(show)}')
                : '$confirmation\nNwarik a9reb ${wantsColocationType ? "colocations" : "logements"} حسب chroutek 👇')
            : (proximityIntent
                ? (hasRadiusMiss
                    ? 'Aucune ${wantsColocationType ? "colocation" : "offre logement"} trouvée dans ce rayon, voici les plus proches disponibles.\n${_buildProximityList(show)}'
                    : 'Voici les ${wantsColocationType ? "colocations" : "logements"} les plus proches:\n${_buildProximityList(show)}')
                : '$confirmation\nJe t’ai trouvé les ${wantsColocationType ? "colocations" : "logements"} les plus proches de tes critères 👇'),
        recommendations: show,
      );
    }

    _sortRecommendations(
      partial,
      budgetCriteria,
      proximityIntent: proximityIntent,
      universityCoords: universityCoords,
    );
    if (requestedCity != null && filteredBase.isEmpty) {
      final alternatives = _nearestCitySuggestions(requestedCity, properties);
      return SmartLogementFilterResponse(
        handled: true,
        language: language,
        message: language == AssistantReplyLanguage.tunisianLatin
            ? 'Ma l9itech ${wantsColocationType ? "colocations" : "logements"} fi $requestedCity pour le moment 😕\n${_buildNoResultGuidance(language, city: requestedCity, alternatives: alternatives)}'
            : language == AssistantReplyLanguage.tunisianArabic
            ? 'ما لقيتش ${wantsColocationType ? "colocations" : "logements"} في $requestedCity توّا 😕\n${_buildNoResultGuidance(language, city: requestedCity, alternatives: alternatives)}'
            : 'Je n’ai trouvé aucune ${wantsColocationType ? "colocation" : "offre logement"} à $requestedCity pour le moment 😕\n${_buildNoResultGuidance(language, city: requestedCity, alternatives: alternatives)}',
      );
    }
    final top = partial.take(5).toList();
    final within = _applyDistanceRadius(top, maxDistanceKm, universityCoords, proximityIntent);
    final show = within.isNotEmpty ? within : top;
    final hasRadiusMiss = proximityIntent && maxDistanceKm != null && within.isEmpty;
    return SmartLogementFilterResponse(
      handled: true,
      language: language,
      message: proximityIntent
          ? (hasRadiusMiss
              ? 'Aucune ${wantsColocationType ? "colocation" : "offre logement"} trouvée dans ce rayon, voici les plus proches disponibles.\n${_buildProximityList(show)}'
              : 'Voici les ${wantsColocationType ? "colocations" : "logements"} les plus proches:\n${_buildProximityList(show)}')
          : '$confirmation\n${buildNoResultMessage(style: language, city: requestedCity, wantsColocationType: wantsColocationType)}\n${_buildNoResultGuidance(language, city: requestedCity, alternatives: _nearestCitySuggestions(requestedCity, properties))}',
      recommendations: show,
    );
  }

  int? _computeBudgetScore(int price, _BudgetCriteria? budgetCriteria) {
    if (budgetCriteria == null) return null;
    final min = budgetCriteria.min;
    final max = budgetCriteria.max;
    if (min == null && max == null) return null;

    if (min != null && max != null) {
      if (price >= min && price <= max) return 100;
      if (price < min) {
        final delta = min - price;
        return delta <= (min * 0.1).round() ? 70 : 30;
      }
      final delta = price - max;
      return delta <= (max * 0.1).round() ? 70 : 30;
    }

    if (max != null) {
      if (price <= max) return 100;
      if (price <= (max * 1.1)) return 70;
      return 30;
    }

    if (min != null) {
      if (price >= min) return 100;
      if (price >= (min * 0.9)) return 70;
      return 30;
    }
    return null;
  }

  int? _computeLocationScore(Property property) {
    final distance = property.campusDistanceKm;
    if (distance == null) return null;
    if (distance <= 1) return 100;
    if (distance <= 3) return 85;
    if (distance <= 5) return 70;
    if (distance <= 8) return 50;
    return 30;
  }

  double _computeGlobalScore({
    required double filterScore,
    double? budgetScore,
    double? locationScore,
    required bool proximityIntent,
  }) {
    final available = <String, double>{'filter': filterScore};
    if (budgetScore != null) available['budget'] = budgetScore;
    if (locationScore != null) available['location'] = locationScore;

    final baseWeights = <String, double>{
      'filter': filterWeight,
      'budget': budgetWeight,
      // In proximity intent, location becomes more decisive while still configurable.
      'location': proximityIntent ? (locationWeight * 1.5) : locationWeight,
    };
    final weightSum = available.keys.fold<double>(0, (sum, k) => sum + (baseWeights[k] ?? 0));
    if (weightSum <= 0) return filterScore;

    var total = 0.0;
    for (final entry in available.entries) {
      final normalizedWeight = (baseWeights[entry.key] ?? 0) / weightSum;
      total += normalizedWeight * entry.value;
    }
    return total;
  }

  void _sortRecommendations(
    List<AssistantRecommendation> items,
    _BudgetCriteria? budgetCriteria, {
    bool proximityIntent = false,
    (double, double)? universityCoords,
  }) {
    items.sort((a, b) {
      if (proximityIntent) {
        final da = _resolveDistanceKm(property: a.property, universityCoords: universityCoords) ??
            double.infinity;
        final db = _resolveDistanceKm(property: b.property, universityCoords: universityCoords) ??
            double.infinity;
        if (da != db) return da.compareTo(db);
      }
      final aGlobal = a.globalScore ?? a.score;
      final bGlobal = b.globalScore ?? b.score;
      if (bGlobal != aGlobal) return bGlobal.compareTo(aGlobal);
      if (b.filterMatchScore != a.filterMatchScore) {
        return b.filterMatchScore.compareTo(a.filterMatchScore);
      }
      if (budgetCriteria != null) {
        final target = _budgetTarget(budgetCriteria);
        final da = (a.property.prix - target).abs();
        final db = (b.property.prix - target).abs();
        if (da != db) return da.compareTo(db);
      }
      if (b.property.logementId != a.property.logementId) {
        return b.property.logementId.compareTo(a.property.logementId);
      }
      return b.property.note.compareTo(a.property.note);
    });
  }

  bool _isProximityIntent(String lower) {
    return _containsAny(
      lower,
      const [
        'proche',
        'pres',
        'près',
        'near',
        'close',
        'qarib',
        'qrib',
        '9ribe',
        '9ribli',
        '9rib',
        '9riba',
        'قريب',
        'قريبة',
        'fac',
        'universite',
        'university',
        'moins de',
        'within',
        'km',
      ],
    );
  }

  double? _extractMaxDistanceKm(String lower) {
    final patterns = <RegExp>[
      RegExp(r'(?:moins de|a moins de|à moins de)\s*(\d+(?:\.\d+)?)\s*km'),
      RegExp(r'within\s*(\d+(?:\.\d+)?)\s*km'),
      RegExp(r'(\d+(?:\.\d+)?)\s*km'),
    ];
    for (final p in patterns) {
      final m = p.firstMatch(lower);
      if (m != null) {
        return double.tryParse(m.group(1) ?? '');
      }
    }
    return null;
  }

  double? _resolveDistanceKm({
    required Property property,
    (double, double)? universityCoords,
  }) {
    if (universityCoords != null &&
        property.latitude != null &&
        property.longitude != null) {
      final distance = _distanceService.calculateDistanceKm(
        lat1: property.latitude!,
        lon1: property.longitude!,
        lat2: universityCoords.$1,
        lon2: universityCoords.$2,
      );
      if (distance.isFinite) {
        return distance;
      }
    }
    if (property.campusDistanceKm != null && property.campusDistanceKm!.isFinite) {
      return property.campusDistanceKm;
    }
    return null;
  }

  List<AssistantRecommendation> _applyDistanceRadius(
    List<AssistantRecommendation> items,
    double? maxDistanceKm,
    (double, double)? universityCoords,
    bool proximityIntent,
  ) {
    if (!proximityIntent || maxDistanceKm == null) return items;
    return items.where((item) {
      final d = _resolveDistanceKm(property: item.property, universityCoords: universityCoords);
      return d != null && d <= maxDistanceKm;
    }).toList(growable: false);
  }

  String _buildSearchConfirmation({
    required AssistantReplyLanguage style,
    required String? city,
    required List<String> filters,
    required _BudgetCriteria? budgetCriteria,
    required bool wantsColocationType,
  }) {
    final parts = <String>[];
    if (filters.isNotEmpty) {
      parts.add(style == AssistantReplyLanguage.tunisianLatin
          ? _joinFiltersForStyle(filters, style)
          : filters.join(', '));
    }
    if (budgetCriteria != null) parts.add(_formatBudgetForLabel(budgetCriteria));
    final filtersText = parts.join(', ');
    switch (style) {
      case AssistantReplyLanguage.french:
        final noun = wantsColocationType ? 'une colocation' : 'un logement';
        if (city != null && filtersText.isNotEmpty) {
          return 'J’ai compris 👌 Je cherche $noun à $city avec : $filtersText.';
        }
        if (city != null) return 'J’ai compris 👌 Je cherche $noun à $city.';
        return 'J’ai compris 👌 Je cherche $noun avec : $filtersText.';
      case AssistantReplyLanguage.tunisianLatin:
        final noun = wantsColocationType ? 'colocation' : 'logement';
        if (city != null && filtersText.isNotEmpty) {
          return 'Fhemtek 👌 Nlawjlek 3la $noun fi $city fih: $filtersText.';
        }
        if (city != null) return 'Fhemtek 👌 Nlawjlek 3la $noun fi $city.';
        return 'Fhemtek 👌 Nlawjlek 3la $noun fih: $filtersText.';
      case AssistantReplyLanguage.tunisianArabic:
        final noun = wantsColocationType ? 'colocation' : 'logement';
        if (city != null && filtersText.isNotEmpty) {
          return 'فهمتك 👌 نلوجلك على $noun في $city فيه: $filtersText.';
        }
        if (city != null) return 'فهمتك 👌 نلوجلك على $noun في $city.';
        return 'فهمتك 👌 نلوجلك على $noun فيه: $filtersText.';
    }
  }

  int _budgetTarget(_BudgetCriteria budgetCriteria) {
    final min = budgetCriteria.min;
    final max = budgetCriteria.max;
    if (min != null && max != null) return ((min + max) / 2).round();
    if (max != null) return max;
    if (min != null) return min;
    return 0;
  }

  String _formatBudgetForLabel(_BudgetCriteria budgetCriteria) {
    final min = budgetCriteria.min;
    final max = budgetCriteria.max;
    if (min != null && max != null) {
      return 'Budget: $min-$max dt';
    }
    if (max != null) return 'Budget <= $max dt';
    if (min != null) return 'Budget >= $min dt';
    return 'Budget';
  }

  String buildNoResultMessage({
    required AssistantReplyLanguage style,
    String? city,
    bool wantsColocationType = false,
  }) {
    switch (style) {
      case AssistantReplyLanguage.french:
        final noun = wantsColocationType ? 'colocation' : 'logement';
        if (city != null) {
          return 'Je n’ai pas trouvé de $noun à $city avec tous tes critères 😕\nJe te montre les résultats les plus proches à $city.';
        }
        return 'Je n’ai trouvé aucune ${wantsColocationType ? "colocation" : "offre logement"} qui correspond à tous tes critères 😕\nJe te montre les résultats les plus proches.';
      case AssistantReplyLanguage.tunisianLatin:
        final noun = wantsColocationType ? 'colocation' : 'logement';
        if (city != null) {
          return 'Ma l9itech $noun fi $city fih kol chroutek 😕\nNwarik a9reb résultats fi $city.';
        }
        return 'Ma l9itech ${wantsColocationType ? "colocation" : "logement"} ymatchi kol chroutek 😕\nNwarik a9reb résultats.';
      case AssistantReplyLanguage.tunisianArabic:
        final noun = wantsColocationType ? 'colocation' : 'logement';
        if (city != null) {
          return 'ما لقيتش $noun في $city مطابق لكل الشروط 😕\nنوريك أقرب résultats في $city.';
        }
        return 'ما لقيتش ${wantsColocationType ? "colocation" : "logement"} مطابق لكل الشروط 😕\nنوريك أقرب résultats.';
    }
  }

  String _buildNoResultGuidance(
    AssistantReplyLanguage style, {
    String? city,
    List<String> alternatives = const [],
  }) {
    final citiesText = alternatives.isEmpty ? '' : alternatives.join(', ');
    switch (style) {
      case AssistantReplyLanguage.french:
        if (citiesText.isNotEmpty) {
          return 'Tu peux essayer ces villes proches: $citiesText. Option rapide: "élargir budget +100dt" ou "enlève un filtre".';
        }
        return 'Option rapide: "élargir budget +100dt" ou "enlève un filtre" pour avoir plus de résultats.';
      case AssistantReplyLanguage.tunisianLatin:
        if (citiesText.isNotEmpty) {
          return 'Tnajem tjarreb villes qrab: $citiesText. Option sra3: "wassa3 budget +100dt" wala "naحي filtre".';
        }
        return 'Option sra3: "wassa3 budget +100dt" wala "naحي filtre" bch nal9a akther résultats.';
      case AssistantReplyLanguage.tunisianArabic:
        if (citiesText.isNotEmpty) {
          return 'تنجم تجرّب مدن قريبة: $citiesText. خيار سريع: "وسّع budget +100dt" ولا "نحّي filtre".';
        }
        return 'خيار سريع: "وسّع budget +100dt" ولا "نحّي filtre" باش نلقالك نتائج أكثر.';
    }
  }

  void _applyFollowUpCriteriaMemory({
    required String lower,
    required String? Function() requestedCity,
    required void Function(String?) setRequestedCity,
    required _BudgetCriteria? Function() budgetCriteria,
    required void Function(_BudgetCriteria?) setBudgetCriteria,
    required List<String> requestedFilters,
    required List<String> requestedTypes,
  }) {
    final previous = _lastCriteria;
    if (previous == null) return;
    final isFollowUp = _isCriteriaFollowUp(lower);
    if (!isFollowUp) return;

    if (requestedCity() == null && previous.city != null) {
      setRequestedCity(previous.city);
    }
    if (budgetCriteria() == null && previous.budget != null) {
      setBudgetCriteria(previous.budget);
    }
    if (previous.filters.isNotEmpty) {
      for (final filter in previous.filters) {
        if (!requestedFilters.contains(filter)) {
          requestedFilters.add(filter);
        }
      }
    }
    if (previous.types.isNotEmpty) {
      for (final type in previous.types) {
        if (!requestedTypes.contains(type)) {
          requestedTypes.add(type);
        }
      }
    }

    final removedFilters = _extractRemovedFilters(lower);
    if (removedFilters.isNotEmpty) {
      requestedFilters.removeWhere((f) => removedFilters.contains(f));
    }
  }

  bool _isCriteriaFollowUp(String lower) {
    return lower.contains('ok') ||
        lower.contains('d accord') ||
        lower.contains('enleve') ||
        lower.contains('enlève') ||
        lower.contains('sans') ||
        lower.contains('supprime') ||
        lower.contains('na7i') ||
        lower.contains('naحي');
  }

  Set<String> _extractRemovedFilters(String lower) {
    final removalMarkers = <String>['enleve', 'enlève', 'sans', 'supprime', 'na7i', 'naحي'];
    final shouldRemove = removalMarkers.any((m) => lower.contains(_normalize(m)));
    if (!shouldRemove) return <String>{};
    final found = <String>{};
    for (final entry in _synonymsConfig) {
      final match = entry.synonyms.any((term) => lower.contains(_normalize(term)));
      if (match) found.add(entry.canonicalName);
    }
    return found;
  }

  List<String> _nearestCitySuggestions(String? requestedCity, List<Property> properties) {
    final requestedCanonical = requestedCity == null ? null : _canonicalizeCity(requestedCity);
    final unique = <String>{};
    for (final property in properties) {
      final city = _canonicalizeCity(property.lieu);
      if (city == null) continue;
      if (requestedCanonical != null && _normalize(city) == _normalize(requestedCanonical)) {
        continue;
      }
      unique.add(city);
    }
    final cities = unique.toList()..sort();
    return cities.take(3).toList(growable: false);
  }

  AssistantReplyLanguage _detectResponseStyle(String rawMessage) {
    final msg = _normalize(rawMessage);

    if (msg.contains('jwbni en francais') ||
        msg.contains('jwbni en français') ||
        msg.contains('reponds en francais') ||
        msg.contains('réponds en français') ||
        msg.contains('en francais') ||
        msg.contains('en français')) {
      return AssistantReplyLanguage.french;
    }
    if (msg.contains('jwbni en arabe') ||
        msg.contains('en arabe') ||
        rawMessage.contains('جاوبني بالعربي') ||
        rawMessage.contains('احكي عربي')) {
      return AssistantReplyLanguage.tunisianArabic;
    }
    if (msg.contains('jwbni tounsi') ||
        msg.contains('arabizi') ||
        msg.contains('franco') ||
        msg.contains('bel tounsi')) {
      return AssistantReplyLanguage.tunisianLatin;
    }

    if (RegExp(r'[\u0600-\u06FF]').hasMatch(rawMessage)) {
      return AssistantReplyLanguage.tunisianArabic;
    }

    final tunisianWords = <String>[
      'nheb',
      'n7eb',
      'nlawej',
      'nlawj',
      'dar',
      'feha',
      'fih',
      '3lech',
      'anehi',
      '5ir',
      'bech',
      'tansa7ni',
      'ktibli',
      'lel',
    ];
    final hasTunisianSignal = tunisianWords.any(
      (p) => RegExp('(^|\\s)${RegExp.escape(_normalize(p))}(\\s|\$)').hasMatch(msg),
    );
    if (hasTunisianSignal) {
      return AssistantReplyLanguage.tunisianLatin;
    }

    final frenchPatterns = <String>[
      'je veux',
      'je cherche',
      'avec',
      'un logement',
      'une chambre',
      'appartement',
      'studio',
      'propriétaire',
      'colocataire',
      'bonjour',
      'donne moi',
      'aide moi',
      'pourquoi',
      'lequel',
    ];
    if (frenchPatterns.any((p) => msg.contains(_normalize(p)))) {
      return AssistantReplyLanguage.french;
    }
    return AssistantReplyLanguage.french;
  }

  String _removeLanguageOverride(String normalizedMessage) {
    return normalizedMessage
        .replaceAll(RegExp(r'\bjwbni en francais\b'), ' ')
        .replaceAll(RegExp(r'\bjwbni en français\b'), ' ')
        .replaceAll(RegExp(r'\bréponds en français\b'), ' ')
        .replaceAll(RegExp(r'\breponds en francais\b'), ' ')
        .replaceAll(RegExp(r'\ben français\b'), ' ')
        .replaceAll(RegExp(r'\ben francais\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _normalize(String value) {
    final normalized = value
        .toLowerCase()
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('à', 'a')
        .replaceAll('ç', 'c')
        .replaceAll("'", ' ');
    final punctuationRemoved = normalized.replaceAll(
      RegExp(r'[^a-z0-9\u0600-\u06FF\s]+'),
      ' ',
    );
    return punctuationRemoved.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool _isBookingOrCancelCommand(String lower) {
    return lower.contains('reservation') ||
        lower.contains('reserver') ||
        lower.contains('annul') ||
        lower.contains('booking') ||
        lower.contains('confirm');
  }

  bool _looksLikeLogementQuery(String lower) {
    return lower.contains('logement') ||
        lower.contains('studio') ||
        lower.contains('chambre') ||
        lower.contains('appartement') ||
        lower.contains('appart') ||
        lower.contains('s+1') ||
        lower.contains('s+2') ||
        lower.contains('maison') ||
        lower.contains('dar') ||
        lower.contains('بيت') ||
        lower.contains('شقة') ||
        lower.contains('pas cher') ||
        lower.contains('cheap') ||
        lower.contains('ghali') ||
        lower.contains('cher') ||
        lower.contains('colocation') ||
        lower.contains('wifi') ||
        lower.contains('parking');
  }

  bool _hasHousingIntentKeyword(String lower) {
    return lower.contains('logement') ||
        lower.contains('dar') ||
        lower.contains('maison') ||
        lower.contains('appartement') ||
        lower.contains('studio') ||
        lower.contains('chambre') ||
        lower.contains('foyer') ||
        lower.contains('location') ||
        lower.contains('louer') ||
        lower.contains('colocation') ||
        lower.contains('binome') ||
        lower.contains('colocataire') ||
        lower.contains('دار') ||
        lower.contains('بيت') ||
        lower.contains('شقة') ||
        lower.contains('غرفة') ||
        lower.contains('سكن');
  }

  bool _wantsColocationType(String lower) {
    return lower.contains('colocation') || lower.contains('co location');
  }

  bool _hasGenericLogementKeyword(String lower) {
    return lower.contains('logement') ||
        lower.contains('dar') ||
        lower.contains('maison') ||
        lower.contains('location') ||
        lower.contains('louer') ||
        lower.contains('دار') ||
        lower.contains('بيت') ||
        lower.contains('سكن');
  }

  _BudgetCriteria? _extractBudgetCriteria(String lower) {
    final betweenPattern = RegExp(
      r'(?:entre|between|min)\s*(\d{2,4})\s*(?:et|to|-)\s*(\d{2,4})',
    );
    final betweenMatch = betweenPattern.firstMatch(lower);
    if (betweenMatch != null) {
      final a = int.tryParse(betweenMatch.group(1) ?? '');
      final b = int.tryParse(betweenMatch.group(2) ?? '');
      if (a != null && b != null) {
        final min = a < b ? a : b;
        final max = a < b ? b : a;
        return _BudgetCriteria(min: min, max: max);
      }
    }

    final maxPattern = RegExp(
      r'(?:max|maximum|moins de|a moins de|à moins de|jusqu.?a|<=)\s*(\d{2,4})',
    );
    final maxMatch = maxPattern.firstMatch(lower);
    if (maxMatch != null) {
      final max = int.tryParse(maxMatch.group(1) ?? '');
      if (max != null) return _BudgetCriteria(max: max);
    }

    final minPattern = RegExp(
      r'(?:min|minimum|plus de|a partir de|à partir de|>=)\s*(\d{2,4})',
    );
    final minMatch = minPattern.firstMatch(lower);
    if (minMatch != null) {
      final min = int.tryParse(minMatch.group(1) ?? '');
      if (min != null) return _BudgetCriteria(min: min);
    }

    final directBudgetPattern = RegExp(
      r'(?:budget|b)\s*(\d{2,4})\s*(dt|tnd|dinar)?',
    );
    final directMatch = directBudgetPattern.firstMatch(lower);
    if (directMatch != null) {
      final max = int.tryParse(directMatch.group(1) ?? '');
      if (max != null) return _BudgetCriteria(max: max);
    }

    final fallback = RegExp(r'(\d{2,4})\s*(dt|tnd|dinar)').firstMatch(lower);
    if (fallback != null) {
      final max = int.tryParse(fallback.group(1) ?? '');
      if (max != null) return _BudgetCriteria(max: max);
    }
    return null;
  }

  String? _extractRequestedCity(String lower, List<Property> properties) {
    for (final entry in _cityAliases.entries) {
      if (RegExp('(^|\\s)${RegExp.escape(_normalize(entry.key))}(\\s|\$)').hasMatch(lower)) {
        return entry.value;
      }
    }
    for (final property in properties) {
      final canonical = _canonicalizeCity(property.lieu);
      if (canonical != null && RegExp('(^|\\s)${RegExp.escape(_normalize(canonical))}(\\s|\$)').hasMatch(lower)) {
        return canonical;
      }
    }
    final tokens = lower.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    for (final token in tokens) {
      final city = _approximateCityFromToken(token, properties);
      if (city != null) return city;
    }
    return null;
  }

  String? _canonicalizeCity(String value) {
    final normalized = _normalize(value);
    if (normalized.isEmpty) return null;
    return _cityAliases[normalized] ?? value.trim();
  }

  List<String> _extractSupportedFilters(String lower) {
    final found = <String>[];
    final seen = <String>{};
    for (final entry in _synonymsConfig) {
      if (entry.synonyms.any((term) => lower.contains(_normalize(term))) &&
          !seen.contains(entry.canonicalName)) {
        seen.add(entry.canonicalName);
        found.add(entry.canonicalName);
      }
    }
    return found;
  }

  List<String> _extractRequestedPropertyTypes(String lower) {
    final types = <String>[];
    void addIf(bool condition, String type) {
      if (condition && !types.contains(type)) types.add(type);
    }

    addIf(lower.contains('studio'), 'studio');
    addIf(
      lower.contains('chambre') ||
          lower.contains('ghorfa') ||
          lower.contains('غرفة'),
      'chambre',
    );
    addIf(
      lower.contains('appartement') ||
          lower.contains('appart') ||
          lower.contains('s+1') ||
          lower.contains('s+2'),
      'appartement',
    );
    addIf(
      lower.contains('maison') || lower.contains('house'),
      'maison',
    );
    return types;
  }

  bool _propertyMatchesAnyType(Property property, List<String> requestedTypes) {
    final propertyType = _normalize(property.type);
    for (final type in requestedTypes) {
      switch (type) {
        case 'studio':
          if (propertyType.contains('studio')) return true;
          break;
        case 'chambre':
          if (propertyType.contains('chambre') || propertyType.contains('room')) {
            return true;
          }
          break;
        case 'appartement':
          if (propertyType.contains('appartement') ||
              propertyType.contains('appart') ||
              propertyType.contains('s+1') ||
              propertyType.contains('s+2')) {
            return true;
          }
          break;
        case 'maison':
          if (propertyType.contains('maison') ||
              propertyType.contains('dar') ||
              propertyType.contains('house')) {
            return true;
          }
          break;
      }
    }
    return false;
  }

  String? _approximateCityFromToken(String token, List<Property> properties) {
    final normalizedToken = _normalize(token);
    if (normalizedToken.length < 4) return null;
    for (final entry in _cityAliases.entries) {
      final key = _normalize(entry.key);
      if (_levenshteinDistance(normalizedToken, key) <= 1) {
        return entry.value;
      }
    }
    for (final property in properties) {
      final canonical = _canonicalizeCity(property.lieu);
      if (canonical == null) continue;
      final city = _normalize(canonical);
      if (_levenshteinDistance(normalizedToken, city) <= 1) {
        return canonical;
      }
    }
    return null;
  }

  int _levenshteinDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    final m = a.length;
    final n = b.length;
    final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
    for (var i = 0; i <= m; i++) {
      dp[i][0] = i;
    }
    for (var j = 0; j <= n; j++) {
      dp[0][j] = j;
    }
    for (var i = 1; i <= m; i++) {
      for (var j = 1; j <= n; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        dp[i][j] = [
          dp[i - 1][j] + 1,
          dp[i][j - 1] + 1,
          dp[i - 1][j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
      }
    }
    return dp[m][n];
  }

  List<String> _extractUnsupportedFilters(String lower) {
    final asksPetsAllowed =
        (lower.contains('animaux accept') ||
            lower.contains('avec animaux') ||
            lower.contains('pet friendly')) &&
        !lower.contains('pas d animaux') &&
        !lower.contains('sans animaux');
    return asksPetsAllowed ? const ['animaux acceptes'] : const [];
  }

  bool _propertyMatchesFilter(Property property, String filter) {
    bool hasWord(List<String> values, List<String> needles) {
      final normalizedValues = values.map(_normalize).join(' ');
      return needles.any(
        (needle) => normalizedValues.contains(_normalize(needle)),
      );
    }

    switch (filter) {
      case 'WIFI':
        return hasWord(property.facilities, ['wifi']) ||
            hasWord(property.amenities, ['wifi']);
      case 'Parking':
        return hasWord(property.facilities, ['parking', 'garage']) ||
            hasWord(property.amenities, ['parking']);
      case 'Ascenseur':
        return hasWord(property.facilities, ['ascenseur']);
      case 'Balcon':
        return hasWord(property.facilities, ['balcon']);
      case 'Meuble':
        return hasWord(property.facilities, ['meuble']) ||
            hasWord(property.amenities, ['meuble']);
      case 'Cuisine equipee':
        return hasWord(property.facilities, ['cuisine equipee', 'cuisine']);
      case 'Climatisation':
        return hasWord(property.facilities, ['climatisation', 'clim']) ||
            hasWord(property.amenities, ['climatisation']);
      case 'Chauffage':
        return hasWord(property.facilities, ['chauffage']);
      case 'Machine a laver':
        return hasWord(property.facilities, ['machine a laver', 'lave linge']);
      case 'Securite':
        return hasWord(property.facilities, ['securite', 'camera', 'gardien']);
      case 'Non fumeur':
        return property.smokingAllowed == false ||
            hasWord(property.rules, ['non fumeur']);
      case 'Pas d\'animaux':
        return property.petsAllowed == false ||
            hasWord(property.rules, ['pas d animaux', 'sans animaux']);
      case 'Heures calmes':
        return hasWord(property.rules, ['heures calmes', 'calme']);
      default:
        return false;
    }
  }

  String _buildShortReason(
    List<String> matched,
    List<String> missing,
    AssistantReplyLanguage language,
    {double? distanceKm, int? proximityScore, bool includeDistanceStatus = false}
  ) {
    final matchedText = matched.join(' + ');
    final proximity =
        (distanceKm != null && proximityScore != null)
        ? 'Distance fac ${distanceKm.toStringAsFixed(1)} km (${_estimateTravelLabel(distanceKm)}), score proximité $proximityScore/25.'
        : null;
    final distanceUnavailable =
        (includeDistanceStatus && distanceKm == null && proximityScore == null)
        ? 'Distance fac non disponible (coordonnées manquantes).'
        : null;
    if (matched.isEmpty && missing.isEmpty) {
      return proximity ?? distanceUnavailable ?? 'Aucun filtre correspondant.';
    }
    if (matched.isEmpty) {
      return proximity ?? distanceUnavailable ?? 'Aucun filtre correspondant.';
    }
    if (missing.isEmpty) {
      if (proximity != null) return '$matchedText disponibles. $proximity';
      if (distanceUnavailable != null) return '$matchedText disponibles. $distanceUnavailable';
      return '$matchedText disponibles.';
    }
    final base = '$matchedText disponibles, mais ${missing.join(', ')} manquante.';
    if (proximity != null) return '$base $proximity';
    if (distanceUnavailable != null) return '$base $distanceUnavailable';
    return base;
  }

  String _buildProximityList(List<AssistantRecommendation> items) {
    final lines = <String>[];
    for (var i = 0; i < items.length && i < 5; i++) {
      final rec = items[i];
      final d = rec.reasons.firstWhere(
        (r) => r.startsWith('distance fac '),
        orElse: () => 'distance fac -',
      );
      final distanceLabel = d.replaceFirst('distance fac ', '');
      final score = rec.locationMatchScore ?? 0;
      final distanceKm = _extractDistanceFromLabel(distanceLabel);
      final travel = distanceKm == null ? null : _estimateTravelLabel(distanceKm);
      final travelPart = travel == null ? '' : ' (~$travel)';
      lines.add('${i + 1}. ${rec.property.nom} — $distanceLabel$travelPart — score proximité $score/25');
    }
    return lines.join('\n');
  }

  String _estimateTravelLabel(double distanceKm) {
    if (!distanceKm.isFinite || distanceKm < 0) return '-';
    // Approximation urbaine simple pour trajet en transport/voiture.
    final minutes = (distanceKm / 25.0 * 60).round();
    if (minutes <= 1) return '1 min';
    return '$minutes min';
  }

  double? _extractDistanceFromLabel(String distanceLabel) {
    final match = RegExp(r'(\d+(?:\.\d+)?)\s*km').firstMatch(distanceLabel);
    if (match == null) return null;
    return double.tryParse(match.group(1) ?? '');
  }

  bool _containsAny(String text, List<String> words) {
    return words.any((word) => text.contains(_normalize(word)));
  }

  String _joinFiltersForStyle(
    List<String> filters,
    AssistantReplyLanguage language,
  ) {
    if (filters.isEmpty) return '';
    if (filters.length == 1) return filters.first;
    if (language == AssistantReplyLanguage.tunisianLatin) {
      return '${filters.sublist(0, filters.length - 1).join(', ')} w ${filters.last}';
    }
    return filters.join(', ');
  }
}
