"use strict";

function normalizeText(value) {
  return String(value || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim();
}

function parseBudget(query) {
  const text = normalizeText(query);

  const maxMatch =
    text.match(/(?:moins de|max(?:imum)?|budget|<=|<)\s*(\d{2,5})/) ||
    text.match(/(\d{2,5})\s*(?:dt|tnd|dinars?|dinars? tunisiens?|€|euros?)/);
  const minMatch = text.match(/(?:plus de|min(?:imum)?|>=|>)\s*(\d{2,5})/);

  return {
    min: minMatch ? Number(minMatch[1]) : null,
    max: maxMatch ? Number(maxMatch[1]) : null,
  };
}

function parseType(query) {
  const text = normalizeText(query);
  const aliases = [
    { key: "studio", values: ["studio"] },
    { key: "apartment", values: ["appartement", "apartment", "flat"] },
    { key: "room", values: ["chambre", "room"] },
    { key: "colocation", values: ["colocation", "coloc"] },
  ];

  for (const alias of aliases) {
    if (alias.values.some((value) => text.includes(value))) {
      return alias.key;
    }
  }
  return null;
}

function parseOptions(query) {
  const text = normalizeText(query);
  const options = [];

  if (text.includes("meuble")) options.push("furnished");
  if (text.includes("coloc") || text.includes("colocation")) options.push("colocation");
  if (text.includes("wifi")) options.push("wifi");
  if (text.includes("clim")) options.push("ac");
  if (text.includes("parking")) options.push("parking");
  if (text.includes("universite") || text.includes("campus") || text.includes("proche")) {
    options.push("near_university");
  }
  if (text.includes("disponible maintenant") || text.includes("immediat")) {
    options.push("available_now");
  }

  return [...new Set(options)];
}

function parseCity(query, knownCities = []) {
  const text = normalizeText(query);
  const localCities = [
    "tunis",
    "sfax",
    "sousse",
    "monastir",
    "ariana",
    "nabeul",
    "ben arous",
    "manouba",
    "kef",
    ...knownCities.map((city) => normalizeText(city)),
  ];

  const uniqueCities = [...new Set(localCities)].filter(Boolean);
  for (const city of uniqueCities) {
    if (!city) continue;
    if (text.includes(city)) {
      if (city === "kef") return "Le Kef";
      return city
        .split(" ")
        .map((word) => word.charAt(0).toUpperCase() + word.slice(1))
        .join(" ");
    }
  }

  return null;
}

function parseIntent(query) {
  const text = normalizeText(query);

  if (text.includes("compare")) return "compare_properties";
  if (text.includes("fiable") || text.includes("suspect") || text.includes("arnaque")) {
    return "analyze_listing";
  }
  if (text.includes("colocataire") || text.includes("roommate")) {
    return "recommend_roommates";
  }
  if (
    text.includes("cherche") ||
    text.includes("logement") ||
    text.includes("studio") ||
    text.includes("appartement") ||
    text.includes("chambre")
  ) {
    return "recommend_housing";
  }
  return "chat";
}

function parseQuery(query, knownCities = []) {
  const budget = parseBudget(query);
  return {
    rawQuery: String(query || "").trim(),
    intent: parseIntent(query),
    type: parseType(query),
    city: parseCity(query, knownCities),
    budgetMin: budget.min,
    budgetMax: budget.max,
    options: parseOptions(query),
  };
}

module.exports = {
  normalizeText,
  parseQuery,
};

