"use strict";

const { parseQuery, normalizeText } = require("./parser");

function parseUserIntent(rawText = "") {
  const text = String(rawText || "").trim();
  const parsed = parseQuery(text);
  const normalized = normalizeText(text);

  let intent = parsed.intent;
  if (
    normalized.includes("colocation avec") ||
    normalized.includes("coloc avec") ||
    normalized.includes("colocataire")
  ) {
    intent = "recommend_roommates";
  }
  if (
    normalized.includes("message") &&
    (normalized.includes("propri") || normalized.includes("coloc"))
  ) {
    intent = "generate_message";
  }

  const preferredGender =
    normalized.includes("filles") || normalized.includes("fille")
      ? "female"
      : normalized.includes("garcons") ||
          normalized.includes("garcon") ||
          normalized.includes("garçon")
        ? "male"
        : null;

  const smokingPreference =
    normalized.includes("non fume") || normalized.includes("non-fume")
      ? false
      : normalized.includes("fume")
        ? true
        : null;

  return {
    intent,
    criteria: {
      maxBudget: parsed.budgetMax,
      city: parsed.city,
      housingType: parsed.type,
      maxDistanceKm: parsed.options.includes("near_university") ? 3 : null,
      preferredGender,
      smokingPreference,
      cleanlinessLevel: normalized.includes("calme") || normalized.includes("ordonn") ? "high" : null,
      schedule: normalized.includes("nuit")
        ? "night"
        : normalized.includes("matin")
          ? "morning"
          : null,
      options: parsed.options,
    },
  };
}

module.exports = {
  parseUserIntent,
};
