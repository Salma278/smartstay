"use strict";

const { normalizeText } = require("./parser");
const { calculateScore, parseCity, normalizeType, parsePrice } = require("./scoring");

function matchesStrictCriteria(property, parsedQuery) {
  const city = parseCity(property);
  const type = normalizeType(property.housing_type ?? property.type);
  const price = parsePrice(property);

  if (parsedQuery.city && city !== normalizeText(parsedQuery.city)) {
    return false;
  }
  if (parsedQuery.type && type !== parsedQuery.type) {
    return false;
  }
  if (parsedQuery.budgetMax != null && (price == null || price > parsedQuery.budgetMax)) {
    return false;
  }
  if (parsedQuery.budgetMin != null && (price == null || price < parsedQuery.budgetMin)) {
    return false;
  }

  return true;
}

function filterProperties(properties, parsedQuery, { strict = true } = {}) {
  if (!strict) {
    return [...properties];
  }
  return properties.filter((property) => matchesStrictCriteria(property, parsedQuery));
}

function sortByScoreDesc(scoredProperties) {
  return [...scoredProperties].sort((a, b) => b.score - a.score);
}

function filterAndSortProperties(properties, parsedQuery, { limit = 5, strict = true } = {}) {
  const filtered = filterProperties(properties, parsedQuery, { strict });
  const scored = filtered.map((property) => {
    const scoring = calculateScore(property, parsedQuery);
    return {
      ...property,
      score: scoring.score,
      scoreBreakdown: scoring.breakdown,
      relevanceReasons: scoring.reasons,
    };
  });

  return sortByScoreDesc(scored).slice(0, Math.max(1, limit));
}

module.exports = {
  matchesStrictCriteria,
  filterProperties,
  sortByScoreDesc,
  filterAndSortProperties,
};

