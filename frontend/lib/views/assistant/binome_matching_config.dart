/*
 * TUN (Assistant Frontend):
 * - Configuration des pondérations/règles de matching binôme.
 * - Hédha commentaire mta3 compréhension rapide avant lecture détail code.
 */

class BinomeMatchingConfig {
  const BinomeMatchingConfig._();

  // Listing strategy
  static const int strictMinScore = 30;
  static const int strongListThreshold = 35;
  static const int strongListMaxResults = 5;
  static const int fallbackListMaxResults = 3;

  // Penalties
  static const int smokingMismatchPenalty = 14;
  static const int petsMismatchPenalty = 4;
  static const int budgetLowCompatibilityPenalty = 8;
  static const int budgetFarCenterPenalty = 4;
  static const int cityMismatchPenalty = 3;
  static const int lifestyleMismatchPenalty = 5;
  static const int cleanlinessMismatchPenalty = 4;
  static const int sleepMismatchPenalty = 1;
  static const int missingFieldPenaltyMultiplier = 2;

  // Budget center fine-tuning
  static const int budgetNearCenterGap = 80;
  static const int budgetFarCenterGap = 250;
  static const int budgetNearCenterBonus = 4;

  // Compatibility labels thresholds
  static const int veryCompatibleMin = 85;
  static const int compatibleMin = 65;
  static const int mediumMin = 45;
}
