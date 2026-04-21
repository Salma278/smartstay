"use strict";

const { parseQuery } = require("./parser");
const { calculateScore, parsePrice } = require("./scoring");
const { filterAndSortProperties } = require("./filter");

function recommendProperties(properties, query, options = {}) {
  const parsed = parseQuery(query, options.knownCities || []);
  const results = filterAndSortProperties(properties, parsed, {
    strict: options.strict !== false,
    limit: options.limit || 5,
  });

  return { parsed, results };
}

function compareTwoProperties(left, right, parsedQuery) {
  const leftScoring = calculateScore(left, parsedQuery);
  const rightScoring = calculateScore(right, parsedQuery);

  const leftPrice = parsePrice(left);
  const rightPrice = parsePrice(right);
  const leftDistance = Number(left.near_university_km ?? left.campusDistanceKm);
  const rightDistance = Number(right.near_university_km ?? right.campusDistanceKm);

  const reasons = [];
  if (leftScoring.score !== rightScoring.score) {
    const best = leftScoring.score > rightScoring.score ? "A" : "B";
    reasons.push(`Le score global favorise ${best} (${leftScoring.score} vs ${rightScoring.score}).`);
  }
  if (Number.isFinite(leftPrice) && Number.isFinite(rightPrice) && leftPrice !== rightPrice) {
    const cheaper = leftPrice < rightPrice ? "A" : "B";
    reasons.push(`Le prix avantage ${cheaper} (${Math.min(leftPrice, rightPrice)} DT).`);
  }
  if (Number.isFinite(leftDistance) && Number.isFinite(rightDistance) && leftDistance !== rightDistance) {
    const closer = leftDistance < rightDistance ? "A" : "B";
    reasons.push(`La distance universitaire avantage ${closer} (${Math.min(leftDistance, rightDistance)} km).`);
  }
  if (reasons.length === 0) {
    reasons.push("Les deux biens sont très proches, aucun avantage net détecté.");
  }

  const winner = leftScoring.score >= rightScoring.score
    ? { side: "A", score: leftScoring.score }
    : { side: "B", score: rightScoring.score };

  return {
    left: { ...left, score: leftScoring.score, scoreBreakdown: leftScoring.breakdown },
    right: { ...right, score: rightScoring.score, scoreBreakdown: rightScoring.breakdown },
    winner,
    reasons,
  };
}

function analyzeListing(property) {
  const reasons = [];
  const price = parsePrice(property);
  const city = String(property.city || "").trim();
  const address = String(property.address || "").trim();
  const description = String(property.description || "").trim();

  if (!description || description.length < 20) {
    reasons.push("description trop courte");
  }
  if (price != null && price < 100) {
    reasons.push("prix anormalement bas");
  }
  if (!city) {
    reasons.push("ville manquante");
  }
  if (!address) {
    reasons.push("adresse manquante");
  }
  if (city && address && !address.toLowerCase().includes(city.toLowerCase())) {
    reasons.push("localisation potentiellement incohérente");
  }

  let status = "fiable";
  if (reasons.length >= 3) status = "suspect";
  else if (reasons.length >= 1) status = "a_verifier";

  return { status, reasons };
}

module.exports = {
  recommendProperties,
  compareTwoProperties,
  analyzeListing,
};

