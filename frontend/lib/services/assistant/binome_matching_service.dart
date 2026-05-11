/*
 * TUN (Assistant Frontend):
 * - Matching binôme/colocation selon compatibilité profils.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

import 'package:flutter/foundation.dart';
import 'package:smartstay/views/assistant/binome_matching_config.dart';
import 'package:smartstay/services/assistant/distance_service.dart';

class BinomeUser {
  const BinomeUser({
    required this.id,
    this.city,
    this.latitude,
    this.longitude,
    this.universityLatitude,
    this.universityLongitude,
    this.minBudget,
    this.maxBudget,
    this.lifestyle,
    this.sleepSchedule,
    this.cleanlinessLevel,
    this.smoking,
    this.pets,
    this.gender,
  });

  final dynamic id;
  final String? city;
  final double? latitude;
  final double? longitude;
  final double? universityLatitude;
  final double? universityLongitude;
  final int? minBudget;
  final int? maxBudget;
  final String? lifestyle;
  final String? sleepSchedule;
  final String? cleanlinessLevel;
  final String? smoking;
  final String? pets;
  final String? gender;

  Map<String, dynamic> toDebugMap() {
    return <String, dynamic>{
      'id': id,
      'city': city,
      'latitude': latitude,
      'longitude': longitude,
      'universityLatitude': universityLatitude,
      'universityLongitude': universityLongitude,
      'minBudget': minBudget,
      'maxBudget': maxBudget,
      'lifestyle': lifestyle,
      'sleepSchedule': sleepSchedule,
      'cleanlinessLevel': cleanlinessLevel,
      'smoking': smoking,
      'pets': pets,
      'gender': gender,
    };
  }
}

class BinomeMatchBreakdown {
  const BinomeMatchBreakdown({
    required this.city,
    required this.budget,
    required this.lifestyle,
    required this.cleanliness,
    required this.sleep,
    required this.rules,
  });

  final int city;
  final int budget;
  final int lifestyle;
  final int cleanliness;
  final int sleep;
  final int rules;

  Map<String, int> toJson() {
    return <String, int>{
      'city': city,
      'budget': budget,
      'lifestyle': lifestyle,
      'cleanliness': cleanliness,
      'sleep': sleep,
      'rules': rules,
    };
  }
}

class BinomeMatchResult {
  const BinomeMatchResult({
    required this.totalScore,
    required this.compatibilityLabel,
    required this.breakdown,
    required this.reasons,
    required this.warnings,
  });

  final int totalScore;
  final String compatibilityLabel;
  final BinomeMatchBreakdown breakdown;
  final List<String> reasons;
  final List<String> warnings;
}

class BinomeScoredUser {
  const BinomeScoredUser({
    required this.user,
    required this.result,
  });

  final BinomeUser user;
  final BinomeMatchResult result;
}

class BinomeMatchingService {
  const BinomeMatchingService({
    DistanceService distanceService = const DistanceService(),
  }) : _distanceService = distanceService;

  final DistanceService _distanceService;

  BinomeMatchResult calculateBinomeMatchScore(BinomeUser a, BinomeUser b) {
    int cityScore = 0;
    int budgetScore = 0;
    int lifestyleScore = 0;
    int cleanlinessScore = 0;
    int sleepScore = 0;
    int rulesScore = 0;
    int genderScore = 0;
    int penalties = 0;
    final reasons = <String>[];
    final warnings = <String>[];

    final cityA = _normalized(a.city);
    final cityB = _normalized(b.city);
    final distanceForZone = _distanceBetweenPreferredZones(a, b);
    if (distanceForZone != null) {
      cityScore = _distanceService.calculateProximityScore(distanceForZone);
      if (distanceForZone <= 2) {
        reasons.add('Même zone géographique');
      }
      if (distanceForZone > 5) {
        warnings.add('Binôme éloigné de ta zone préférée (${distanceForZone.toStringAsFixed(1)} km)');
      }
    } else if (cityA != null && cityB != null) {
      if (cityA == cityB) {
        cityScore = 25;
        reasons.add('Même ville');
      } else {
        penalties += BinomeMatchingConfig.cityMismatchPenalty;
        warnings.add('Villes différentes');
      }
    } else {
      warnings.add('Localisation incomplète (matching moins précis)');
    }

    final budgetA = _budgetRange(a.minBudget, a.maxBudget);
    final budgetB = _budgetRange(b.minBudget, b.maxBudget);
    if (budgetA != null && budgetB != null) {
      final overlapPercent = _overlapPercent(budgetA, budgetB);
      if (overlapPercent > 70) {
        budgetScore = 20;
        reasons.add('Budget compatible');
      } else if (overlapPercent > 40) {
        budgetScore = 10;
        reasons.add('Budget partiellement compatible');
      } else {
        penalties += BinomeMatchingConfig.budgetLowCompatibilityPenalty;
        warnings.add('Budget peu compatible');
      }
      final centerA = ((budgetA.min + budgetA.max) / 2).round();
      final centerB = ((budgetB.min + budgetB.max) / 2).round();
      final centerGap = (centerA - centerB).abs();
      if (centerGap <= BinomeMatchingConfig.budgetNearCenterGap) {
        budgetScore += BinomeMatchingConfig.budgetNearCenterBonus;
      } else if (centerGap >= BinomeMatchingConfig.budgetFarCenterGap) {
        penalties += BinomeMatchingConfig.budgetFarCenterPenalty;
      }
    } else {
      warnings.add('Budget incomplet (matching moins précis)');
    }

    final lifestyleA = _normalized(a.lifestyle);
    final lifestyleB = _normalized(b.lifestyle);
    if (lifestyleA != null && lifestyleB != null) {
      if (lifestyleA == lifestyleB) {
        lifestyleScore = 20;
        reasons.add('Style de vie similaire');
      } else if (_isLifestyleCompatible(lifestyleA, lifestyleB)) {
        lifestyleScore = 10;
        reasons.add('Style de vie compatible');
      } else {
        penalties += BinomeMatchingConfig.lifestyleMismatchPenalty;
        warnings.add('Style de vie différent');
      }
    } else {
      warnings.add('Style de vie non renseigné');
    }

    final cleanlinessA = _cleanlinessValue(a.cleanlinessLevel);
    final cleanlinessB = _cleanlinessValue(b.cleanlinessLevel);
    if (cleanlinessA != null && cleanlinessB != null) {
      final diff = (cleanlinessA - cleanlinessB).abs();
      if (diff == 0) {
        cleanlinessScore = 10;
        reasons.add('Même niveau de propreté');
      } else if (diff == 1) {
        cleanlinessScore = 5;
      } else {
        penalties += BinomeMatchingConfig.cleanlinessMismatchPenalty;
        warnings.add('Différence de propreté');
      }
    } else {
      warnings.add('Préférence propreté incomplète');
    }

    final sleepA = _normalized(a.sleepSchedule);
    final sleepB = _normalized(b.sleepSchedule);
    if (sleepA != null && sleepB != null) {
      if (sleepA == sleepB) {
        sleepScore = 10;
        reasons.add('Horaires compatibles');
      } else if (sleepA == 'flexible' || sleepB == 'flexible') {
        sleepScore = 5;
      } else {
        penalties += BinomeMatchingConfig.sleepMismatchPenalty;
        warnings.add('Horaires différents');
      }
    } else {
      warnings.add('Horaires non renseignés');
    }

    final smokingA = _normalized(a.smoking);
    final smokingB = _normalized(b.smoking);
    if (smokingA != null && smokingB != null) {
      if (smokingA == smokingB) {
        rulesScore += 5;
      } else {
        penalties += BinomeMatchingConfig.smokingMismatchPenalty;
        warnings.add('Préférence tabac différente');
      }
    } else {
      warnings.add('Préférence tabac inconnue');
    }

    final petsA = _normalized(a.pets);
    final petsB = _normalized(b.pets);
    if (petsA != null && petsB != null) {
      if (petsA == petsB) {
        rulesScore += 5;
      } else {
        penalties += BinomeMatchingConfig.petsMismatchPenalty;
        warnings.add('Préférence animaux différente');
      }
    } else {
      warnings.add('Préférence animaux inconnue');
    }

    final genderA = _normalized(a.gender);
    final genderB = _normalized(b.gender);
    if (genderA != null && genderB != null) {
      if (genderA == 'any' || genderB == 'any') {
        genderScore += 4;
      } else if (genderA == genderB) {
        genderScore += 8;
        reasons.add('Préférence de genre compatible');
      } else {
        penalties += 5;
        warnings.add('Préférence de genre différente');
      }
    }

    final completenessPenalty = _completenessPenalty(a, b);
    final total = cityScore +
        budgetScore +
        lifestyleScore +
        cleanlinessScore +
        sleepScore +
        rulesScore +
        genderScore -
        penalties -
        completenessPenalty;

    final breakdown = BinomeMatchBreakdown(
      city: cityScore,
      budget: budgetScore,
      lifestyle: lifestyleScore,
      cleanliness: cleanlinessScore,
      sleep: sleepScore,
      rules: rulesScore,
    );

    final result = BinomeMatchResult(
      totalScore: total.clamp(0, 100),
      compatibilityLabel: _compatibilityLabel(total),
      breakdown: breakdown,
      reasons: reasons,
      warnings: warnings,
    );

    debugPrint('USER_A: ${a.toDebugMap()}');
    debugPrint('USER_B: ${b.toDebugMap()}');
    debugPrint('MATCH_SCORE: ${result.totalScore}');
    debugPrint('BREAKDOWN: ${breakdown.toJson()}');

    return result;
  }

  List<BinomeScoredUser> getTopMatches(BinomeUser currentUser, List<BinomeUser> users) {
    final scored = <BinomeScoredUser>[];
    for (final user in users) {
      if (user.id == currentUser.id) {
        continue;
      }
      scored.add(
        BinomeScoredUser(
          user: user,
          result: calculateBinomeMatchScore(currentUser, user),
        ),
      );
    }

    scored.sort((a, b) {
      final scoreCompare = b.result.totalScore.compareTo(a.result.totalScore);
      if (scoreCompare != 0) return scoreCompare;
      return b.result.reasons.length.compareTo(a.result.reasons.length);
    });
    return scored
        .take(BinomeMatchingConfig.strongListMaxResults)
        .toList(growable: false);
  }

  String _compatibilityLabel(int score) {
    if (score >= BinomeMatchingConfig.veryCompatibleMin) return 'Très compatible';
    if (score >= BinomeMatchingConfig.compatibleMin) return 'Compatible';
    if (score >= BinomeMatchingConfig.mediumMin) return 'Moyen';
    return 'Peu compatible';
  }

  String? _normalized(String? value) {
    final trimmed = value?.trim().toLowerCase();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  ({int min, int max})? _budgetRange(int? minBudget, int? maxBudget) {
    if (minBudget == null || maxBudget == null) return null;
    if (minBudget > maxBudget) return null;
    return (min: minBudget, max: maxBudget);
  }

  int _overlapPercent(({int min, int max}) a, ({int min, int max}) b) {
    final overlapMin = a.min > b.min ? a.min : b.min;
    final overlapMax = a.max < b.max ? a.max : b.max;
    final overlap = (overlapMax - overlapMin).clamp(0, 1 << 30);
    if (overlap <= 0) return 0;

    final lengthA = (a.max - a.min).abs();
    final lengthB = (b.max - b.min).abs();
    final base = lengthA < lengthB ? lengthA : lengthB;
    if (base <= 0) {
      final pointInsideA = a.min >= b.min && a.min <= b.max;
      final pointInsideB = b.min >= a.min && b.min <= a.max;
      return (pointInsideA || pointInsideB) ? 100 : 0;
    }
    return ((overlap / base) * 100).round();
  }

  bool _isLifestyleCompatible(String a, String b) {
    final x = _normalizeLifestyleToken(a);
    final y = _normalizeLifestyleToken(b);
    return (x == 'calm' && y == 'mixed') ||
        (x == 'mixed' && y == 'calm') ||
        (x == 'social' && y == 'mixed') ||
        (x == 'mixed' && y == 'social');
  }

  int? _cleanlinessValue(String? value) {
    final v = _normalized(value);
    switch (v) {
      case 'low':
        return 0;
      case 'medium':
        return 1;
      case 'high':
        return 2;
      default:
        return null;
    }
  }

  double? _distanceBetweenPreferredZones(BinomeUser a, BinomeUser b) {
    final aLat = a.universityLatitude ?? a.latitude;
    final aLon = a.universityLongitude ?? a.longitude;
    final bLat = b.universityLatitude ?? b.latitude;
    final bLon = b.universityLongitude ?? b.longitude;
    if (aLat == null || aLon == null || bLat == null || bLon == null) {
      return null;
    }
    final distance = _distanceService.calculateDistanceKm(
      lat1: aLat,
      lon1: aLon,
      lat2: bLat,
      lon2: bLon,
    );
    return distance.isFinite ? distance : null;
  }

  String _normalizeLifestyleToken(String value) {
    final v = value.trim().toLowerCase();
    if (v.contains('calm') || v.contains('quiet') || v.contains('calme')) return 'calm';
    if (v.contains('social') || v.contains('party')) return 'social';
    return 'mixed';
  }

  int _completenessPenalty(BinomeUser a, BinomeUser b) {
    var missing = 0;
    if (_normalized(a.city) == null || _normalized(b.city) == null) missing++;
    if (_budgetRange(a.minBudget, a.maxBudget) == null ||
        _budgetRange(b.minBudget, b.maxBudget) == null) {
      missing++;
    }
    if (_normalized(a.lifestyle) == null || _normalized(b.lifestyle) == null) missing++;
    if (_normalized(a.sleepSchedule) == null || _normalized(b.sleepSchedule) == null) missing++;
    if (_cleanlinessValue(a.cleanlinessLevel) == null ||
        _cleanlinessValue(b.cleanlinessLevel) == null) {
      missing++;
    }
    return missing * BinomeMatchingConfig.missingFieldPenaltyMultiplier;
  }
}
