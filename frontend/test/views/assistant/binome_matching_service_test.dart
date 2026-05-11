import 'package:flutter_test/flutter_test.dart';
import 'package:smartstay/services/assistant/binome_matching_service.dart';

void main() {
  const service = BinomeMatchingService();

  test('perfect match returns score above 80', () {
    const a = BinomeUser(
      id: 1,
      city: 'Tunis',
      minBudget: 400,
      maxBudget: 700,
      lifestyle: 'mixed',
      sleepSchedule: 'flexible',
      cleanlinessLevel: 'high',
      smoking: 'no',
      pets: 'no',
      gender: 'f',
    );
    const b = BinomeUser(
      id: 2,
      city: 'Tunis',
      minBudget: 420,
      maxBudget: 680,
      lifestyle: 'mixed',
      sleepSchedule: 'flexible',
      cleanlinessLevel: 'high',
      smoking: 'no',
      pets: 'no',
      gender: 'f',
    );

    final result = service.calculateBinomeMatchScore(a, b);
    expect(result.totalScore, greaterThan(80));
    expect(result.compatibilityLabel, 'Très compatible');
    expect(result.breakdown.city, 25);
  });

  test('partial match returns score between 50 and 70', () {
    const a = BinomeUser(
      id: 1,
      city: 'Tunis',
      minBudget: 400,
      maxBudget: 650,
      lifestyle: 'calm',
      sleepSchedule: 'early',
      cleanlinessLevel: 'high',
      smoking: 'no',
      pets: 'no',
    );
    const b = BinomeUser(
      id: 2,
      city: 'Tunis',
      minBudget: 500,
      maxBudget: 750,
      lifestyle: 'mixed',
      sleepSchedule: 'late',
      cleanlinessLevel: 'medium',
      smoking: 'no',
      pets: 'yes',
    );

    final result = service.calculateBinomeMatchScore(a, b);
    expect(result.totalScore, inInclusiveRange(50, 70));
    expect(result.compatibilityLabel, anyOf('Compatible', 'Moyen'));
  });

  test('incompatible match returns score below 40', () {
    const a = BinomeUser(
      id: 1,
      city: 'Tunis',
      minBudget: 300,
      maxBudget: 450,
      lifestyle: 'calm',
      sleepSchedule: 'early',
      cleanlinessLevel: 'high',
      smoking: 'no',
      pets: 'no',
    );
    const b = BinomeUser(
      id: 2,
      city: 'Sfax',
      minBudget: 700,
      maxBudget: 900,
      lifestyle: 'social',
      sleepSchedule: 'late',
      cleanlinessLevel: 'low',
      smoking: 'yes',
      pets: 'yes',
    );

    final result = service.calculateBinomeMatchScore(a, b);
    expect(result.totalScore, lessThan(40));
    expect(result.compatibilityLabel, 'Peu compatible');
    expect(result.warnings, isNotEmpty);
  });

  test('missing data is handled safely with defaults', () {
    const a = BinomeUser(
      id: 1,
      city: null,
      minBudget: null,
      maxBudget: null,
      lifestyle: null,
      sleepSchedule: null,
      cleanlinessLevel: null,
      smoking: null,
      pets: null,
    );
    const b = BinomeUser(
      id: 2,
      city: null,
      minBudget: null,
      maxBudget: null,
      lifestyle: null,
      sleepSchedule: null,
      cleanlinessLevel: null,
      smoking: null,
      pets: null,
    );

    final result = service.calculateBinomeMatchScore(a, b);
    expect(result.totalScore, 0);
    expect(result.compatibilityLabel, 'Peu compatible');
    expect(result.reasons, isEmpty);
  });

  test('getTopMatches returns top 5 sorted by descending score', () {
    const current = BinomeUser(
      id: 1,
      city: 'Tunis',
      minBudget: 400,
      maxBudget: 700,
      lifestyle: 'mixed',
      sleepSchedule: 'flexible',
      cleanlinessLevel: 'high',
      smoking: 'no',
      pets: 'no',
    );

    final users = <BinomeUser>[
      const BinomeUser(id: 1, city: 'Tunis'),
      const BinomeUser(id: 2, city: 'Tunis', minBudget: 420, maxBudget: 680, lifestyle: 'mixed', sleepSchedule: 'flexible', cleanlinessLevel: 'high', smoking: 'no', pets: 'no'),
      const BinomeUser(id: 3, city: 'Tunis', minBudget: 550, maxBudget: 850, lifestyle: 'mixed', sleepSchedule: 'late', cleanlinessLevel: 'medium', smoking: 'no', pets: 'yes'),
      const BinomeUser(id: 4, city: 'Sfax', minBudget: 700, maxBudget: 900, lifestyle: 'social', sleepSchedule: 'late', cleanlinessLevel: 'low', smoking: 'yes', pets: 'yes'),
      const BinomeUser(id: 5, city: 'Tunis', minBudget: 430, maxBudget: 690, lifestyle: 'calm', sleepSchedule: 'flexible', cleanlinessLevel: 'high', smoking: 'no', pets: 'no'),
      const BinomeUser(id: 6, city: 'Ariana', minBudget: 400, maxBudget: 600, lifestyle: 'mixed', sleepSchedule: 'early', cleanlinessLevel: 'medium', smoking: 'no', pets: 'no'),
      const BinomeUser(id: 7, city: 'Bizerte', minBudget: 200, maxBudget: 300, lifestyle: 'social', sleepSchedule: 'late', cleanlinessLevel: 'low', smoking: 'yes', pets: 'yes'),
    ];

    final top = service.getTopMatches(current, users);
    expect(top.length, 5);
    for (var i = 0; i < top.length - 1; i++) {
      expect(top[i].result.totalScore, greaterThanOrEqualTo(top[i + 1].result.totalScore));
    }
    expect(top.any((x) => x.user.id == 1), isFalse);
  });
}
