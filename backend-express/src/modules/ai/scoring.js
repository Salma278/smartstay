"use strict";

const { normalizeText } = require("./parser");

const WEIGHTS = {
  budget: 0.4,
  location: 0.3,
  type: 0.2,
  options: 0.1,
};

function normalizeType(value) {
  const text = normalizeText(value);
  if (text.includes("studio")) return "studio";
  if (text.includes("coloc")) return "colocation";
  if (text.includes("chambre") || text.includes("room")) return "room";
  if (text.includes("appartement") || text.includes("apartment") || text.includes("flat")) {
    return "apartment";
  }
  return text || null;
}

function parsePrice(property) {
  const raw = property.rent_monthly ?? property.price ?? property.prix ?? null;
  const numeric = Number(raw);
  return Number.isFinite(numeric) ? numeric : null;
}

function parseCity(property) {
  const city = property.city ?? property.lieu ?? property.location ?? "";
  return normalizeText(city);
}

function evaluateOptions(property, parsedQuery) {
  if (!parsedQuery.options || parsedQuery.options.length === 0) {
    return { score: 100, matched: [], missing: [] };
  }

  const matched = [];
  const missing = [];
  const features = normalizeText(
    [
      property.description,
      property.details,
      property.housing_type,
      property.type,
      property.tags,
      property.amenities,
    ]
      .filter(Boolean)
      .join(" ")
  );

  for (const option of parsedQuery.options) {
    if (option === "available_now") {
      if (property.available_now === true) matched.push(option);
      else missing.push(option);
      continue;
    }
    if (option === "near_university") {
      const distance = Number(property.near_university_km ?? property.campusDistanceKm);
      if (Number.isFinite(distance) && distance <= 3) matched.push(option);
      else if (features.includes("univers")) matched.push(option);
      else missing.push(option);
      continue;
    }
    if (features.includes(option.replace("_", " "))) matched.push(option);
    else missing.push(option);
  }

  const score = parsedQuery.options.length === 0
    ? 100
    : Math.round((matched.length / parsedQuery.options.length) * 100);
  return { score, matched, missing };
}

function calculateScore(property, parsedQuery) {
  const price = parsePrice(property);
  const propertyCity = parseCity(property);
  const propertyType = normalizeType(property.housing_type ?? property.type);

  let budgetScore = 100;
  if (parsedQuery.budgetMax != null) {
    if (price == null) budgetScore = 0;
    else if (price <= parsedQuery.budgetMax) budgetScore = 100;
    else {
      const overflow = price - parsedQuery.budgetMax;
      const ratio = overflow / Math.max(1, parsedQuery.budgetMax);
      budgetScore = Math.max(0, Math.round(100 - ratio * 220));
    }
  }

  let locationScore = 100;
  if (parsedQuery.city) {
    const requestedCity = normalizeText(parsedQuery.city);
    locationScore = propertyCity === requestedCity ? 100 : 0;
  }

  let typeScore = 100;
  if (parsedQuery.type) {
    typeScore = propertyType === parsedQuery.type ? 100 : 0;
  }

  const optionsEvaluation = evaluateOptions(property, parsedQuery);
  const optionsScore = optionsEvaluation.score;

  const score = Math.round(
    budgetScore * WEIGHTS.budget +
      locationScore * WEIGHTS.location +
      typeScore * WEIGHTS.type +
      optionsScore * WEIGHTS.options
  );

  const reasons = [];
  if (parsedQuery.budgetMax != null && budgetScore >= 90) reasons.push("dans ton budget");
  if (parsedQuery.city && locationScore === 100) reasons.push("dans la ville demandée");
  if (parsedQuery.type && typeScore === 100) reasons.push("correspond au type demandé");
  if (optionsEvaluation.matched.length > 0) {
    reasons.push(`options respectées: ${optionsEvaluation.matched.join(", ")}`);
  }
  if (reasons.length === 0) reasons.push("bon compromis global");

  return {
    score,
    breakdown: {
      budget: budgetScore,
      location: locationScore,
      type: typeScore,
      options: optionsScore,
    },
    reasons,
  };
}

module.exports = {
  WEIGHTS,
  calculateScore,
  parsePrice,
  parseCity,
  normalizeType,
};

