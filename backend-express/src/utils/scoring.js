"use strict";

function clamp(n, min = 0, max = 100) {
  return Math.max(min, Math.min(max, n));
}

function haversineDistanceKm(lat1, lon1, lat2, lon2) {
  if ([lat1, lon1, lat2, lon2].some((v) => typeof v !== "number")) return null;
  const R = 6371;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLon = ((lon2 - lon1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
}

function scoreHousing(property, criteria = {}, studentProfile = {}) {
  let budget = 70;
  if (criteria.maxBudget && property.rent_monthly) {
    budget = property.rent_monthly <= criteria.maxBudget ? 100 : clamp(100 - ((property.rent_monthly - criteria.maxBudget) / criteria.maxBudget) * 100);
  }

  let typeScore = 70;
  if (criteria.housingType) {
    typeScore = property.housing_type === criteria.housingType ? 100 : 40;
  }

  let distanceScore = 70;
  if (
    criteria.maxDistanceKm &&
    studentProfile.university_latitude &&
    studentProfile.university_longitude &&
    property.latitude &&
    property.longitude
  ) {
    const d = haversineDistanceKm(
      Number(studentProfile.university_latitude),
      Number(studentProfile.university_longitude),
      Number(property.latitude),
      Number(property.longitude)
    );
    if (d !== null) {
      distanceScore = d <= criteria.maxDistanceKm ? 100 : clamp(100 - ((d - criteria.maxDistanceKm) * 15));
    }
  }

  let availabilityScore = 80;
  if (criteria.availableFrom && property.available_from) {
    const from = new Date(criteria.availableFrom).getTime();
    const propDate = new Date(property.available_from).getTime();
    availabilityScore = propDate <= from ? 100 : 60;
  }

  const total = Math.round(
    budget * 0.35 + distanceScore * 0.25 + typeScore * 0.2 + availabilityScore * 0.2
  );

  return {
    score: clamp(total),
    breakdown: {
      budget,
      distance: distanceScore,
      type: typeScore,
      availability: availabilityScore,
    },
  };
}

function scoreRoommate(candidate, criteria = {}, myProfile = {}) {
  const budgetDiff = Math.abs((candidate.budget_max || 0) - (criteria.maxBudget || myProfile.budget_max || 0));
  const budget = budgetDiff <= 100 ? 100 : clamp(100 - budgetDiff / 5);

  const smokingMatch =
    criteria.smokingPreference === undefined || criteria.smokingPreference === null
      ? 80
      : candidate.smoking === criteria.smokingPreference
        ? 100
        : 30;

  const cleanlinessMatch =
    !criteria.cleanlinessLevel || !candidate.cleanliness_level
      ? 80
      : candidate.cleanliness_level === criteria.cleanlinessLevel
        ? 100
        : 60;

  const scheduleMatch =
    !criteria.schedule || !candidate.schedule_type
      ? 80
      : candidate.schedule_type === criteria.schedule
        ? 100
        : 55;

  const total = Math.round(
    budget * 0.35 + smokingMatch * 0.25 + cleanlinessMatch * 0.2 + scheduleMatch * 0.2
  );

  return {
    score: clamp(total),
    breakdown: {
      budget,
      smoking: smokingMatch,
      cleanliness: cleanlinessMatch,
      schedule: scheduleMatch,
    },
  };
}

module.exports = {
  scoreHousing,
  scoreRoommate,
  haversineDistanceKm,
  clamp,
};
