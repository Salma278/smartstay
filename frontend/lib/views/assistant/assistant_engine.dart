/*
 * TUN (Assistant Frontend):
 * - Moteur assistant local: logique de traitement/dispatch des requêtes.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/views/home/property.dart';
import 'package:smartstay/views/home/property_filter.dart';

class AssistantRecommendation {
  const AssistantRecommendation({
    required this.property,
    required this.score,
    required this.reasons,
    this.filterMatchScore = 0,
    this.budgetMatchScore,
    this.locationMatchScore,
    this.globalScore,
    this.matchedFilters = const [],
    this.missingFilters = const [],
    this.shortReason,
  });

  final Property property;
  final double score;
  final List<String> reasons;
  final int filterMatchScore;
  final int? budgetMatchScore;
  final int? locationMatchScore;
  final double? globalScore;
  final List<String> matchedFilters;
  final List<String> missingFilters;
  final String? shortReason;
}

class AssistantReply {
  const AssistantReply({
    required this.message,
    this.recommendations = const [],
  });

  final String message;
  final List<AssistantRecommendation> recommendations;
}

class AssistantEngine {
  AssistantReply buildWelcome({
    required List<Property> properties,
    required PropertyFilter activeFilter,
    required AssistantMemorySnapshot memory,
  }) {
    final recommendations = _rankProperties(
      properties: properties,
      memory: memory,
      activeFilter: activeFilter,
      query: '',
    ).take(3).toList();

    final preferenceSummary = _describePreferences(memory, activeFilter);
    final intro = preferenceSummary.isEmpty
        ? 'Je peux t’aider à trouver un logement selon ton budget, la ville, la proximité de l’université, le type de logement et la disponibilité.'
        : 'J’ai analysé tes préférences. $preferenceSummary';

    return AssistantReply(
      message:
          '$intro Dis-moi par exemple: "studio à moins de 300 dt", "près de l’université", "colocation disponible maintenant" ou "pourquoi tu me recommandes ce logement ?".',
      recommendations: recommendations,
    );
  }

  AssistantReply respond({
    required String message,
    required List<Property> properties,
    required PropertyFilter activeFilter,
    required AssistantMemorySnapshot memory,
  }) {
    final query = message.trim();
    if (query.isEmpty) {
      return buildWelcome(
        properties: properties,
        activeFilter: activeFilter,
        memory: memory,
      );
    }

    final ranked = _rankProperties(
      properties: properties,
      memory: memory,
      activeFilter: activeFilter,
      query: query,
    );

    if (ranked.isEmpty) {
      return const AssistantReply(
        message:
            'Je n’ai pas trouvé de logement vraiment pertinent avec cette demande. Essaie avec un budget, un type de logement ou une ville.',
      );
    }

    final top = ranked.take(3).toList();
    final criteria = _extractCriteria(query, properties);
    final explanationPrefix = criteria.isEmpty
        ? 'Voici les logements les plus pertinents selon tes préférences et ton historique.'
        : 'J’ai filtré selon ${criteria.join(', ')}.';

    final best = top.first;
    final why = best.reasons.take(3).join(', ');

    return AssistantReply(
      message:
          '$explanationPrefix Je te recommande d’abord "${best.property.nom}" parce qu’il est $why.',
      recommendations: top,
    );
  }

  List<AssistantRecommendation> _rankProperties({
    required List<Property> properties,
    required AssistantMemorySnapshot memory,
    required PropertyFilter activeFilter,
    required String query,
  }) {
    final lowerQuery = query.toLowerCase();
    final maxBudget = _extractBudget(lowerQuery);
    final requestedType = _extractType(lowerQuery);
    final requestedCity = _extractCity(lowerQuery, properties);
    final wantsImmediate = _containsAny(lowerQuery, [
      'maintenant',
      'immediat',
      'immédiat',
      'disponible',
    ]);
    final wantsNearCampus = _containsAny(lowerQuery, [
      'universite',
      'université',
      'campus',
      'proche',
    ]);

    final favoriteProperties = properties
        .where(
          (property) =>
              memory.favoritePropertyIds.contains(property.logementId),
        )
        .toList();
    final viewedProperties = properties
        .where(
          (property) => memory.viewedPropertyIds.contains(property.logementId),
        )
        .toList();

    final favoriteTypes = favoriteProperties
        .map((p) => p.type.toLowerCase())
        .toList();
    final favoriteCities = favoriteProperties
        .map((p) => p.lieu.toLowerCase())
        .toList();
    final viewedTypes = viewedProperties
        .map((p) => p.type.toLowerCase())
        .toList();
    final viewedCities = viewedProperties
        .map((p) => p.lieu.toLowerCase())
        .toList();

    final ranked = <AssistantRecommendation>[];

    for (final property in properties) {
      double score = 0;
      final reasons = <String>[];

      if (maxBudget != null) {
        if (property.prix <= maxBudget) {
          score += 26;
          reasons.add('dans ton budget');
        } else {
          score -= 18;
        }
      }

      if (requestedType != null) {
        if (property.type.toLowerCase().contains(requestedType)) {
          score += 24;
          reasons.add('un ${property.type.toLowerCase()}');
        } else {
          score -= 10;
        }
      }

      if (requestedCity != null) {
        if (property.lieu.toLowerCase().contains(requestedCity)) {
          score += 24;
          reasons.add('situé à ${property.lieu}');
        } else {
          score -= 10;
        }
      }

      if (wantsImmediate && property.availableNow) {
        score += 18;
        reasons.add('disponible immédiatement');
      }

      if (wantsNearCampus) {
        final campusDistance = property.campusDistanceKm;
        if (campusDistance != null && campusDistance <= 3) {
          score += 18;
          reasons.add('proche de l’université');
        } else if (campusDistance != null && campusDistance <= 8) {
          score += 10;
          reasons.add('à distance correcte du campus');
        }
      }

      if (activeFilter.selectedCategory != 'All' &&
          property.type.toLowerCase().contains(
            activeFilter.selectedCategory.toLowerCase(),
          )) {
        score += 10;
      }

      if (activeFilter.selectedCity != null &&
          property.lieu.toLowerCase() ==
              activeFilter.selectedCity!.toLowerCase()) {
        score += 10;
      }

      if (favoriteTypes.contains(property.type.toLowerCase())) {
        score += 12;
        reasons.add('cohérent avec tes favoris');
      }

      if (favoriteCities.contains(property.lieu.toLowerCase())) {
        score += 12;
        reasons.add('dans une zone que tu consultes souvent');
      }

      if (viewedTypes.contains(property.type.toLowerCase())) {
        score += 8;
      }

      if (viewedCities.contains(property.lieu.toLowerCase())) {
        score += 8;
      }

      if (memory.searchHistory.any(
        (item) => item.toLowerCase().contains(property.lieu.toLowerCase()),
      )) {
        score += 8;
      }

      if (memory.searchHistory.any(
        (item) => item.toLowerCase().contains(property.type.toLowerCase()),
      )) {
        score += 8;
      }

      if (property.note >= 4.0) {
        score += 8;
      } else if (property.reviewCount == 0) {
        score += 4;
      }

      if (property.availableNow) {
        score += 4;
      }

      if (property.campusDistanceKm != null) {
        score += (12 - property.campusDistanceKm!).clamp(0, 12);
      }

      ranked.add(
        AssistantRecommendation(
          property: property,
          score: score,
          reasons: reasons.isEmpty ? ['pertinent pour ton profil'] : reasons,
        ),
      );
    }

    ranked.sort((a, b) => b.score.compareTo(a.score));
    return ranked;
  }

  List<String> _extractCriteria(String query, List<Property> properties) {
    final criteria = <String>[];
    final budget = _extractBudget(query);
    final type = _extractType(query);
    final city = _extractCity(query, properties);

    if (budget != null) {
      criteria.add('un budget jusqu’à $budget dt');
    }
    if (type != null) {
      criteria.add('le type "$type"');
    }
    if (city != null) {
      criteria.add('la ville "$city"');
    }
    if (_containsAny(query, [
      'maintenant',
      'disponible',
      'immediat',
      'immédiat',
    ])) {
      criteria.add('la disponibilité immédiate');
    }
    if (_containsAny(query, ['universite', 'université', 'campus', 'proche'])) {
      criteria.add('la proximité de l’université');
    }

    return criteria;
  }

  String _describePreferences(
    AssistantMemorySnapshot memory,
    PropertyFilter activeFilter,
  ) {
    final parts = <String>[];

    if (memory.favoritePropertyIds.isNotEmpty) {
      parts.add('Tu as déjà ${memory.favoritePropertyIds.length} favori(s)');
    }
    if (memory.viewedPropertyIds.isNotEmpty) {
      parts.add(
        'et ${memory.viewedPropertyIds.length} logement(s) consulté(s)',
      );
    }
    if (activeFilter.maxPrice < 1000 || activeFilter.minPrice > 0) {
      parts.add(
        'avec un budget actif entre ${activeFilter.minPrice.toInt()} et ${activeFilter.maxPrice.toInt()} dt',
      );
    }

    return parts.join(', ');
  }

  int? _extractBudget(String query) {
    final match = RegExp(r'(\d{2,4})\s*(dt|tnd|€|euros?)?').firstMatch(query);
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  String? _extractType(String query) {
    const types = ['studio', 'colocation', 'appartement'];
    for (final type in types) {
      if (query.contains(type)) return type;
    }
    return null;
  }

  String? _extractCity(String query, List<Property> properties) {
    for (final property in properties) {
      final city = property.lieu.trim().toLowerCase();
      if (city.isNotEmpty && query.contains(city)) {
        return city;
      }
    }
    return null;
  }

  bool _containsAny(String query, List<String> words) {
    return words.any((word) => query.contains(word));
  }
}
