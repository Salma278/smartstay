/*
 *
 * - Y7added chnya niyet user (search, info, comparaison, suivi...).
 * - 3la hasb intent, ynajjem ybaddel flow mta3 traitement.
 * - Faida: réponses a9wa selon el besoin réel.
 */
"use strict";

const CITY_DICTIONARY = [
  "tunis",
  "kef",
  "le kef",
  "sfax",
  "sousse",
  "monastir",
  "nabeul",
  "ariana",
  "manouba",
  "bizerte",
  "gabes",
  "kairouan",
];

const TYPE_ALIASES = {
  studio: "studio",
  appartement: "appartement",
  apartment: "appartement",
  appart: "appartement",
  chambre: "chambre",
  colocation: "colocation",
  coloc: "colocation",
};

const POSITIVE_OPTIONS = [
  { key: "meuble", label: "meublé", patterns: ["meuble", "meublé", "furnished"] },
  { key: "colocation", label: "colocation", patterns: ["colocation", "coloc"] },
  { key: "proche_universite", label: "proche université", patterns: ["universite", "université", "campus", "isi"] },
  { key: "non_fumeur", label: "non fumeur", patterns: ["non fumeur", "non-fumeur", "non fumeuse", "non-fumeuse"] },
  { key: "filles", label: "entre filles", patterns: ["filles", "fille"] },
  { key: "calme", label: "calme", patterns: ["calme", "tranquille"] },
];

function normalize(text = "") {
  return String(text || "")
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .trim();
}

function containsAny(text, words = []) {
  return words.some((word) => text.includes(normalize(word)));
}

function parseBudget(rawText = "") {
  const text = normalize(rawText);
  const match =
    text.match(/(?:moins de|max(?:imum)?|budget(?:\s+max)?|jusqua|jusqu a)\s*(\d{2,5})/) ||
    text.match(/(\d{2,5})\s*(?:dt|tnd|dinar|dinars|eur|€)/);
  return match ? Number(match[1]) : null;
}

function parseType(rawText = "") {
  const text = normalize(rawText);
  for (const [alias, normalizedType] of Object.entries(TYPE_ALIASES)) {
    if (text.includes(alias)) return normalizedType;
  }
  return null;
}

function parseCity(rawText = "", fallback = null) {
  const text = normalize(rawText);
  const found = CITY_DICTIONARY.find((city) => text.includes(city));
  if (!found) return fallback || null;
  if (found === "le kef") return "kef";
  return found;
}

function parseOptions(rawText = "") {
  const text = normalize(rawText);
  return POSITIVE_OPTIONS.filter((option) => containsAny(text, option.patterns)).map((option) => option.label);
}

function parseUserQuery(rawText = "", profilePreferences = {}) {
  const text = normalize(rawText);
  const type = parseType(text) || profilePreferences.logementType || null;
  const ville = parseCity(text, normalize(profilePreferences.location || ""));
  const budget = parseBudget(text) ?? (profilePreferences.budget ? Number(profilePreferences.budget) : null);
  const options = parseOptions(text);

  return {
    rawText,
    normalizedText: text,
    type,
    ville,
    budget,
    options,
    wantsRoommate: containsAny(text, ["colocation", "colocataire", "coloc"]),
    wantsComparison: containsAny(text, ["comparer", "compare", "comparaison"]),
    wantsMessage: containsAny(text, ["redige", "ecris", "message"]) && containsAny(text, ["proprietaire", "colocataire", "coloc"]),
    wantsReliability: containsAny(text, ["fiable", "arnaque", "suspect", "incoherent", "incoherente"]),
  };
}

function propertyText(property = {}) {
  return normalize(
    `${property.title || ""} ${property.description || ""} ${property.city || ""} ${property.location || ""} ${
      property.address || ""
    }`
  );
}

function isFurnishedProperty(property = {}) {
  const text = propertyText(property);
  const amenities = Array.isArray(property.amenities)
    ? property.amenities.map((x) => normalize(String(x))).join(" ")
    : normalize(JSON.stringify(property.amenities || {}));

  return containsAny(`${text} ${amenities}`, ["meuble", "meublé", "furnished"]);
}

function strictFilterProperties(properties = [], query = {}) {
  return properties.filter((property) => {
    const cityText = normalize(property.city || property.location || "");
    const details = normalize(property.details || "");
    const price = Number(property.price || 0);

    if (query.type && query.type !== "chambre" && details !== query.type) return false;
    if (query.type === "chambre" && !containsAny(details, ["chambre", "studio", "appartement"])) return false;
    if (query.budget && price > Number(query.budget)) return false;
    if (query.ville && query.ville.length >= 2 && !cityText.includes(query.ville)) return false;
    if (query.options.includes("meublé") && !isFurnishedProperty(property)) return false;

    return true;
  });
}

function scoreProperty(property = {}, query = {}) {
  let score = 0;
  const reasons = [];
  const budget = query.budget ? Number(query.budget) : null;
  const price = Number(property.price || 0);
  const type = normalize(property.details || "");
  const city = normalize(property.city || property.location || "");
  const distance = property.campusDistanceKm === null || property.campusDistanceKm === undefined
    ? null
    : Number(property.campusDistanceKm);

  if (budget) {
    if (price <= budget) {
      const ratio = budget > 0 ? price / budget : 1;
      const budgetScore = Math.max(10, Math.round(35 * (1 - ratio) + 15));
      score += budgetScore;
      reasons.push("dans ton budget");
    }
  } else {
    score += 20;
  }

  if (query.type && query.type !== "chambre") {
    if (type === query.type) {
      score += 30;
      reasons.push("correspond au type demandé");
    }
  } else {
    score += 15;
  }

  if (query.ville) {
    if (city.includes(query.ville)) {
      score += 20;
      reasons.push("dans la ville demandée");
    }
  } else {
    score += 10;
  }

  if (query.options.includes("meublé") && isFurnishedProperty(property)) {
    score += 10;
    reasons.push("meublé");
  }

  if (query.options.includes("proche université")) {
    if (distance !== null && distance <= 3) {
      score += 12;
      reasons.push("proche de l'université");
    } else if (distance !== null && distance <= 8) {
      score += 6;
      reasons.push("distance raisonnable du campus");
    }
  } else if (distance !== null && distance <= 3) {
    score += 4;
  }

  if (property.availableNow === true) {
    score += 5;
    reasons.push("disponible maintenant");
  }

  return {
    score: Math.max(0, Math.min(100, score)),
    reasons: reasons.length ? reasons : ["pertinent pour ta recherche"],
  };
}

function matchRoommate(userPrefs = {}, profile = {}) {
  let score = 0;
  const reasons = [];
  const targetBudget = userPrefs.budget ? Number(userPrefs.budget) : null;
  const candidateBudget = profile.budget ? Number(profile.budget) : null;

  if (targetBudget && candidateBudget) {
    const diff = Math.abs(targetBudget - candidateBudget);
    const budgetScore = Math.max(0, 35 - Math.round(diff / 20));
    score += budgetScore;
    if (budgetScore >= 20) reasons.push("budget compatible");
  } else {
    score += 15;
  }

  if (userPrefs.preferredGender && userPrefs.preferredGender !== "any") {
    if (profile.gender === userPrefs.preferredGender) {
      score += 20;
      reasons.push("préférence de genre respectée");
    }
  } else {
    score += 10;
  }

  if (userPrefs.nonSmoker === true) {
    if (profile.smoking === false) {
      score += 20;
      reasons.push("non fumeur");
    }
  } else {
    score += 8;
  }

  if (userPrefs.cleanliness && profile.cleanliness) {
    if (normalize(userPrefs.cleanliness) === normalize(profile.cleanliness)) {
      score += 15;
      reasons.push("habitudes de vie proches");
    }
  } else {
    score += 8;
  }

  if (userPrefs.ville && profile.location) {
    if (normalize(profile.location).includes(normalize(userPrefs.ville))) {
      score += 10;
      reasons.push("même zone recherchée");
    }
  } else {
    score += 5;
  }

  return {
    compatibilityScore: Math.max(0, Math.min(100, score)),
    reasons: reasons.length ? reasons : ["profil globalement compatible"],
  };
}

function buildNaturalHousingResponse(query = {}, ranked = []) {
  const cityText = query.ville ? ` à ${query.ville}` : "";
  const typeText = query.type ? ` un ${query.type}` : " un logement";
  const budgetText = query.budget ? ` avec un budget max de ${query.budget} TND` : "";

  if (!ranked.length) {
    return `Je n'ai pas trouvé${typeText}${cityText}${budgetText}. Tu peux élargir la ville, augmenter un peu le budget, ou retirer une contrainte.`;
  }

  const top = ranked[0];
  return `Voici les logements les plus adaptés${cityText}. J'ai priorisé ceux qui respectent${budgetText || " ton budget"} et ton besoin de${typeText}. Le meilleur choix pour commencer est "${top.title}" car il est ${top.reasons.slice(0, 2).join(" et ")}.`;
}

module.exports = {
  normalize,
  parseUserQuery,
  strictFilterProperties,
  scoreProperty,
  matchRoommate,
  buildNaturalHousingResponse,
};

