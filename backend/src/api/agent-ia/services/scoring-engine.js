/*
 * - Service hedha y7seb score mta3 pertinence/results ranking.
 * - Y9aren bin critères (budget, zone, préférences...) w y3ti note.
 * - El output mte3ou y7aded chnouwa yatla3 l user louwel.
 */
"use strict";

/**
 * Service: Scoring Engine
 * Intelligently scores and ranks filtered candidates
 * Weighted scoring: budget(30%) + distance(20%) + preferences(40%) + reviews(10%)
 *
 * Returns candidates with:
 * - compatibilityScore (0-100)
 * - scoreBreakdown (detailed scoring)
 * - reasons (list of why this match)
 * - concerns (potential issues)
 */

const { calculateDistance } = require("./db-query-builder");

/**
 * Score and rank logements based on user fit
 * @param {array} candidates - Array of logement objects from DB
 * @param {object} userProfile - User profile data
 * @param {object} criteria - Search criteria
 * @returns {array} Candidates sorted by compatibility score (highest first)
 */
async function scoreLogements(candidates, userProfile, criteria) {
  if (!candidates || candidates.length === 0) {
    return [];
  }

  const scoredCandidates = candidates.map((candidate) => {
    const score = calculateLogementScore(candidate, userProfile, criteria);
    return {
      ...candidate,
      compatibilityScore: score.total,
      scoreBreakdown: score.breakdown,
      matchReasons: score.reasons,
      concerns: score.concerns,
    };
  });

  // Sort by compatibility score (highest first)
  return scoredCandidates.sort((a, b) => b.compatibilityScore - a.compatibilityScore);
}

/**
 * Calculate score for a single logement
 * Weights: budget(30%) + distance(20%) + preferences(40%) + reviews(10%)
 */
function calculateLogementScore(logement, userProfile, criteria) {
  const scores = {
    budget: scoreBudgetFit(logement.price, criteria.budget),
    distance: scoreDistanceFit(logement, userProfile, criteria.distance),
    preferences: scorePreferencesFit(logement, criteria.preferences),
    reviews: scoreReviewsQuality(logement.reviews),
  };

  const weights = {
    budget: 0.3,
    distance: 0.2,
    preferences: 0.4,
    reviews: 0.1,
  };

  const total = Math.round(
    scores.budget * weights.budget +
      scores.distance * weights.distance +
      scores.preferences * weights.preferences +
      scores.reviews * weights.reviews
  );

  const reasons = generateReasons(scores, logement, userProfile, criteria);
  const concerns = generateConcerns(scores, logement, criteria);

  return {
    total: clamp(total, 0, 100),
    breakdown: scores,
    reasons,
    concerns,
  };
}

/**
 * Score budget fit (0-100)
 * 100 = exact budget, decreases further away
 */
function scoreBudgetFit(logementPrice, criteria) {
  if (!criteria || (!criteria.max && !criteria.min)) {
    return 75; // Neutral if no budget specified
  }

  const { max, min } = criteria;

  // If price is outside range, low score
  if (max && logementPrice > max) {
    const overage = ((logementPrice - max) / max) * 100;
    return Math.max(0, 100 - overage);
  }

  if (min && logementPrice < min) {
    const underage = ((min - logementPrice) / min) * 100;
    return Math.max(50, 100 - underage); // Min 50 for too cheap
  }

  // Price in range
  if (max && min) {
    const midpoint = (max + min) / 2;
    const distance = Math.abs(logementPrice - midpoint) / ((max - min) / 2);
    return Math.round(100 - distance * 20); // Max deviation = 20 points
  }

  // Price in range of one boundary
  if (max) {
    const distance = max - logementPrice;
    return Math.min(100, 100 - (distance / max) * 10);
  }

  return 80; // Some budget match
}

/**
 * Score distance fit (0-100)
 * 100 = very close, decreases with distance
 */
function scoreDistanceFit(logement, userProfile, maxDistanceKm) {
  if (!logement.latitude || !logement.longitude) {
    return 60; // Neutral if no coordinates
  }

  if (!userProfile.latitude || !userProfile.longitude) {
    return 60;
  }

  if (!maxDistanceKm) {
    return 75; // No distance preference
  }

  const distance = calculateDistance(
    userProfile.latitude,
    userProfile.longitude,
    logement.latitude,
    logement.longitude
  );

  // Distance scoring
  if (distance <= 0.5) return 100; // Very close
  if (distance <= 1) return 95;
  if (distance <= 2) return 90;
  if (distance <= 3) return 85;
  if (distance <= 5) return 80;
  if (distance <= 10) return 70;
  if (distance <= maxDistanceKm) return 50;

  return 0; // Outside acceptable distance
}

/**
 * Score preferences fit (0-100)
 * Based on user's preferred amenities and restrictions
 */
function scorePreferencesFit(logement, preferences) {
  if (!preferences || Object.keys(preferences).length === 0) {
    return 70; // Neutral
  }

  let score = 100;
  let matchedCount = 0;
  let totalChecked = 0;

  // Smoking preference
  if (preferences.smoking !== undefined) {
    totalChecked++;
    if (
      (preferences.smoking === false && logement.smokingAllowed === false) ||
      (preferences.smoking === true && logement.smokingAllowed === true)
    ) {
      matchedCount++;
    } else {
      score -= 15; // Important mismatch
    }
  }

  // Pets preference
  if (preferences.pets !== undefined) {
    totalChecked++;
    if (
      (preferences.pets === false && logement.petsAllowed === false) ||
      (preferences.pets === true && logement.petsAllowed === true)
    ) {
      matchedCount++;
    } else {
      score -= 10;
    }
  }

  // Furnished
  if (preferences.furnished !== undefined) {
    totalChecked++;
    if (preferences.furnished === logement.isFurnished) {
      matchedCount++;
    } else {
      score -= 5;
    }
  }

  // Type match
  if (preferences.type && preferences.type === logement.details) {
    matchedCount++;
    totalChecked++;
  }

  // Amenities match
  const amenities = logement.amenities || [];
  const desiredAmenities = preferences.amenities || [];

  if (desiredAmenities.length > 0) {
    const matchedAmenities = desiredAmenities.filter((a) =>
      amenities.includes(a)
    ).length;
    const amenityScore =
      (matchedAmenities / desiredAmenities.length) * 20;
    score += amenityScore;
  }

  return clamp(score, 0, 100);
}

/**
 * Score review quality (0-100)
 * Based on average rating and number of reviews
 */
function scoreReviewsQuality(reviews) {
  if (!reviews || reviews.length === 0) {
    return 70; // Neutral if no reviews
  }

  const avgRating =
    reviews.reduce((sum, r) => sum + (r.rating || 0), 0) / reviews.length;

  // Normalize 1-5 rating to 0-100
  const ratingScore = (avgRating / 5) * 100;

  // Consider recency (more recent reviews = higher weight)
  const now = Date.now();
  const recentReviews = reviews.filter((r) => {
    const reviewDate = new Date(r.createdAt).getTime();
    const daysOld = (now - reviewDate) / (1000 * 60 * 60 * 24);
    return daysOld < 365; // Last year
  });

  const recencyBonus = Math.min(10, recentReviews.length / 2);

  return clamp(ratingScore + recencyBonus, 0, 100);
}

/**
 * Generate human-readable reasons for the score
 */
function generateReasons(scores, logement, userProfile, criteria) {
  const reasons = [];

  // Budget reason
  if (criteria.budget?.max) {
    if (logement.price <= criteria.budget.max) {
      reasons.push(
        `Budget: ✅ ${logement.price}DT (dans votre limite de ${criteria.budget.max}DT)`
      );
    } else {
      reasons.push(
        `Budget: ⚠️  ${logement.price}DT (dépasse de ${logement.price - criteria.budget.max}DT)`
      );
    }
  }

  // Distance reason
  if (userProfile.latitude && logement.latitude) {
    const distance = calculateDistance(
      userProfile.latitude,
      userProfile.longitude,
      logement.latitude,
      logement.longitude
    );
    if (distance < 2) {
      reasons.push(`Localisation: ✅ ${distance.toFixed(1)}km (très proche)`);
    } else if (distance < 5) {
      reasons.push(`Localisation: ✅ ${distance.toFixed(1)}km (accessible)`);
    } else {
      reasons.push(`Localisation: ⚠️  ${distance.toFixed(1)}km`);
    }
  }

  // Type match
  if (criteria.preferences?.type === logement.details) {
    reasons.push(`Type: ✅ ${logement.details} (conforme)`);
  }

  // Amenities
  const amenities = logement.amenities || [];
  if (amenities.length > 0) {
    reasons.push(
      `Équipements: ${amenities.slice(0, 3).join(", ")}${amenities.length > 3 ? "..." : ""}`
    );
  }

  // Reviews
  if (logement.reviews && logement.reviews.length > 0) {
    const avgRating =
      logement.reviews.reduce((sum, r) => sum + (r.rating || 0), 0) /
      logement.reviews.length;
    const stars = "⭐".repeat(Math.round(avgRating));
    reasons.push(
      `Avis: ${stars} (${logement.reviews.length} évaluations)`
    );
  }

  return reasons;
}

/**
 * Generate list of concerns/issues
 */
function generateConcerns(scores, logement, criteria) {
  const concerns = [];

  if (scores.budget < 50) {
    concerns.push("Dépasse significativement le budget");
  }

  if (scores.distance < 50) {
    concerns.push("Éloigné de votre localisation préférée");
  }

  if (scores.preferences < 50) {
    concerns.push("Ne correspond pas à vos préférences principales");
  }

  if (logement.reviews && logement.reviews.length > 0) {
    const avgRating =
      logement.reviews.reduce((sum, r) => sum + (r.rating || 0), 0) /
      logement.reviews.length;
    if (avgRating < 3) {
      concerns.push("Avis négatifs des occupants précédents");
    }
  }

  return concerns;
}

/**
 * Score roommates for compatibility matching
 */
async function scoreRoommates(candidates, userProfile, criteria) {
  if (!candidates || candidates.length === 0) {
    return [];
  }

  const scoredCandidates = candidates.map((candidate) => {
    const score = calculateRoommateScore(candidate, userProfile, criteria);
    return {
      ...candidate,
      compatibilityScore: score.total,
      scoreBreakdown: score.breakdown,
      matchReasons: score.reasons,
    };
  });

  return scoredCandidates.sort((a, b) => b.compatibilityScore - a.compatibilityScore);
}

/**
 * Calculate roommate compatibility score
 */
function calculateRoommateScore(roommate, userProfile, criteria) {
  const scores = {
    budget: scoreBudgetFit(roommate.budget || 0, criteria.budget),
    location: scoreLocationMatch(roommate.preferredLocation, criteria.location),
    lifestyle: scoreLifestyleMatch(roommate, criteria),
    preferences: scoreRoommatePreferences(roommate, criteria.preferences),
  };

  const weights = {
    budget: 0.25,
    location: 0.25,
    lifestyle: 0.3,
    preferences: 0.2,
  };

  const total = Math.round(
    scores.budget * weights.budget +
      scores.location * weights.location +
      scores.lifestyle * weights.lifestyle +
      scores.preferences * weights.preferences
  );

  const reasons = [
    `Budget: ${roommate.budget || "non spécifié"}DT (vous: ${userProfile.budget}DT)`,
    `Style de vie: ${roommate.lifestylePreference || "flexible"}`,
    roommate.gender ? `Genre: ${roommate.gender}` : null,
  ].filter(Boolean);

  return {
    total: clamp(total, 0, 100),
    breakdown: scores,
    reasons,
  };
}

function scoreLocationMatch(roommateLocation, userLocation) {
  if (!roommateLocation || !userLocation) return 70;
  if (
    roommateLocation.toLowerCase() === userLocation.toLowerCase()
  ) {
    return 100;
  }
  return 60;
}

function scoreLifestyleMatch(roommate, criteria) {
  if (!criteria.roommates?.type) return 70;

  if (roommate.lifestylePreference === criteria.roommates.type) {
    return 100;
  }
  if (roommate.lifestylePreference === "any") {
    return 80;
  }
  return 50;
}

function scoreRoommatePreferences(roommate, preferences) {
  let score = 100;

  if (preferences.smoking !== undefined) {
    if (roommate.smoking === preferences.smoking) {
      // Match
    } else {
      score -= 20;
    }
  }

  if (preferences.pets !== undefined) {
    if (roommate.petsAllowed === preferences.pets) {
      // Match
    } else {
      score -= 15;
    }
  }

  return clamp(score, 0, 100);
}

function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value));
}

module.exports = {
  scoreLogements,
  scoreRoommates,
  calculateLogementScore,
  calculateRoommateScore,
};
