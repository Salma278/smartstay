/*- Yfasser texte user w ykharrej entities/filters structurés.
 * - Exemple: budget, ville, type logement, contraintes.
 * - El parsing hedha ysahel barcha 3la db-query-builder.
 */
"use strict";

const Anthropic = require("@anthropic-ai/sdk");

/**
 * Service: Query Parser
 * Converts natural language user input into structured search criteria
 * Uses Claude to understand context and extract filtering parameters
 *
 * Input: "studio <300dt près de l'université disponible maintenant"
 * Output: { budget: { max: 300 }, type: "studio", location: "université", availability: "now", ... }
 */

const client = new Anthropic({
  apiKey: process.env.ANTHROPIC_API_KEY,
});

/**
 * Extract structured search criteria from user natural language input
 * @param {string} userMessage - User's natural language query
 * @param {object} userProfile - User's stored profile for fallback preferences
 * @returns {object} Structured criteria: { budget, type, location, distance, availability, preferences, ... }
 */
async function parseUserQuery(userMessage, userProfile = {}) {
  if (!userMessage || typeof userMessage !== "string") {
    throw new Error("Message utilisateur invalide");
  }

  const extractionPrompt = `
You are a housing search query parser. Extract structured criteria from the user's natural language input.

USER MESSAGE: "${userMessage}"

USER PROFILE (for fallback preferences):
${JSON.stringify(userProfile, null, 2)}

EXTRACTION TASK:
Parse the user message and extract search criteria. Return a JSON object with these fields:

{
  "budget": {
    "min": <number or null>,
    "max": <number or null>,
    "currency": "dt" or "€" or null
  },
  "type": <"studio" | "T1" | "T2" | "T3+" | "colocation" | "chambre" | null>,
  "location": <string (city, area, university name) or null>,
  "distance": {
    "value": <number or null>,
    "unit": "km" or null
  },
  "availability": <"now" | "specific_date" | "flexible" or null>,
  "availableFrom": <"YYYY-MM-DD" or null>,
  "availableTo": <"YYYY-MM-DD" or null>,
  "preferences": {
    "wifi": <boolean or null>,
    "parking": <boolean or null>,
    "furnished": <boolean or null>,
    "pets": <boolean or null>,
    "smoking": <boolean or null>,
    "shared": <boolean or null>,
    "kitchen": <boolean or null>,
    "balcony": <boolean or null>
  },
  "roommates": {
    "wanted": <boolean or null>,
    "count": <number or null>,
    "gender": <"any" | "male" | "female" or null>,
    "smoking": <"any" | "no" | "yes" or null>,
    "type": <"sociable" | "quiet" | "any" or null>
  },
  "duration": <"short_term" | "medium_term" | "long_term" (12+ months) | null>,
  "amenities": <["wifi", "parking", ...] or null>,
  "confidence": <0.1-1.0 as decimal - how confident about parsing>,
  "ambiguous_fields": [<list of fields that were unclear>],
  "fallback_used": {
    "field": <field_name>,
    "reason": <why fallback was used>
  }
}

PARSING RULES:
1. Extract numbers for budget (handle dt, €, $, k, etc.)
2. Recognize housing types: studio, T1, T2, T3+, colocation, chambre (room)
3. Extract locations: city names, neighborhoods, university names, "near X", "close to X"
4. Parse dates: "now", "today", "tomorrow", "01/05", "2026-05-01", "May 1st", etc.
5. Identify preferences: wifi, parking, furnished, pets, smoking, shared kitchen, balcony
6. Detect roommate preferences: gender, lifestyle (sociable/quiet), smoking status
7. If unclear or missing data: use user profile fallback (if available)
8. Set confidence score based on how clearly the user expressed criteria
9. Mark ambiguous fields that might need clarification

OUTPUT:
Return ONLY valid JSON, no markdown, no extra text.
`;

  try {
    const response = await client.messages.create({
      model: process.env.CLAUDE_MODEL || "claude-opus-4-6",
      max_tokens: 1024,
      messages: [
        {
          role: "user",
          content: extractionPrompt,
        },
      ],
    });

    // Extract JSON from response
    const content = response.content[0];
    if (content.type !== "text") {
      throw new Error("Unexpected response type from Claude");
    }

    let parsed;
    try {
      parsed = JSON.parse(content.text);
    } catch (jsonError) {
      // Try to extract JSON from markdown code blocks
      const jsonMatch = content.text.match(/```(?:json)?\n?([\s\S]*?)\n?```/);
      if (jsonMatch) {
        parsed = JSON.parse(jsonMatch[1]);
      } else {
        throw new Error(
          `Invalid JSON response from Claude: ${content.text.substring(0, 100)}`
        );
      }
    }

    // Validate required structure
    validateParsedCriteria(parsed);

    // Apply user profile fallbacks if needed
    if (userProfile && Object.keys(userProfile).length > 0) {
      parsed = applyProfileFallbacks(parsed, userProfile);
    }

    return parsed;
  } catch (error) {
    strapi.log.error("Query Parser Error:", error);
    throw new Error(`Failed to parse search query: ${error.message}`);
  }
}

/**
 * Validate that parsed criteria has expected structure
 */
function validateParsedCriteria(criteria) {
  if (!criteria || typeof criteria !== "object") {
    throw new Error("Parsed criteria must be an object");
  }

  // Check for required top-level fields
  const requiredFields = [
    "budget",
    "type",
    "location",
    "availability",
    "preferences",
    "confidence",
  ];
  for (const field of requiredFields) {
    if (!(field in criteria)) {
      throw new Error(`Missing required field: ${field}`);
    }
  }

  // Budget validation
  if (criteria.budget) {
    if (criteria.budget.max && criteria.budget.max > 10000) {
      criteria.budget.max = 10000; // Cap at reasonable max
    }
    if (criteria.budget.min && criteria.budget.min < 0) {
      criteria.budget.min = 0;
    }
  }

  // Distance validation
  if (criteria.distance && criteria.distance.value) {
    if (criteria.distance.value > 50) {
      criteria.distance.value = 50; // Cap at 50km
    }
  }

  // Confidence validation
  if (
    criteria.confidence < 0 ||
    criteria.confidence > 1 ||
    typeof criteria.confidence !== "number"
  ) {
    criteria.confidence = 0.5;
  }
}

/**
 * Apply user profile fallbacks for missing criteria
 */
function applyProfileFallbacks(parsed, userProfile) {
  const fallbacks = [];

  // Budget fallback
  if (!parsed.budget.max && userProfile.budget) {
    parsed.budget.max = userProfile.budget;
    fallbacks.push({
      field: "budget",
      reason: "Used from user profile",
    });
  }

  // Location fallback
  if (!parsed.location && userProfile.preferredLocation) {
    parsed.location = userProfile.preferredLocation;
    fallbacks.push({
      field: "location",
      reason: "Used from user profile",
    });
  }

  // Duration fallback
  if (!parsed.duration && userProfile.duration) {
    parsed.duration = userProfile.duration;
    fallbacks.push({
      field: "duration",
      reason: "Used from user profile",
    });
  }

  // Preferences fallback
  if (userProfile.preferences) {
    if (parsed.preferences.smoking === null && userProfile.preferences.smoking !== undefined) {
      parsed.preferences.smoking = userProfile.preferences.smoking;
      fallbacks.push({
        field: "preferences.smoking",
        reason: "Used from user profile",
      });
    }
    if (parsed.preferences.pets === null && userProfile.preferences.pets !== undefined) {
      parsed.preferences.pets = userProfile.preferences.pets;
      fallbacks.push({
        field: "preferences.pets",
        reason: "Used from user profile",
      });
    }
  }

  if (fallbacks.length > 0) {
    parsed.fallback_used = fallbacks;
  }

  return parsed;
}

/**
 * Normalize and clean parsed criteria for database query building
 */
function normalizeCriteria(criteria) {
  return {
    budget: {
      min: criteria.budget?.min || null,
      max: criteria.budget?.max || null,
    },
    type: normalizeLodgingType(criteria.type),
    location: criteria.location ? criteria.location.trim().toLowerCase() : null,
    distance: criteria.distance?.value || null,
    availability: criteria.availability || null,
    availableFrom: criteria.availableFrom || null,
    availableTo: criteria.availableTo || null,
    preferences: criteria.preferences || {},
    roommates: criteria.roommates || {},
    duration: criteria.duration || null,
    confidence: criteria.confidence || 0.5,
    ambiguous: criteria.ambiguous_fields || [],
    fallbacks: criteria.fallback_used || [],
  };
}

/**
 * Normalize housing type to database values
 */
function normalizeLodgingType(type) {
  if (!type) return null;

  const mapping = {
    studio: "studio",
    t1: "t1",
    t2: "t2",
    "t3+": "t3",
    colocation: "colocation",
    chambre: "chambre",
    room: "chambre",
    apartment: "appartement",
    flat: "appartement",
  };

  return mapping[type?.toLowerCase()] || null;
}

/**
 * Check if parsing had low confidence and needs clarification
 */
function needsClarification(criteria) {
  return (
    criteria.confidence < 0.6 ||
    (criteria.ambiguous_fields && criteria.ambiguous_fields.length > 0)
  );
}

/**
 * Generate clarification prompt for ambiguous queries
 */
function generateClarificationPrompt(criteria) {
  const ambiguous = criteria.ambiguous_fields || [];

  if (ambiguous.length === 0) {
    return null;
  }

  const prompts = {
    budget:
      "Quel est ton budget maximum mensuel pour le logement? (en DT ou €)",
    type: "Préfères-tu un studio, un T1, une colocation, ou une chambre?",
    location: "Où préfères-tu habiter? (quartier, ville, près d'une université)",
    availability:
      "Quand as-tu besoin d'un logement? (maintenant, date spécifique)",
    roommates:
      "Préfères-tu un logement seul ou en colocation? Quel type de colocataires?",
  };

  return ambiguous
    .filter((field) => field in prompts)
    .map((field) => prompts[field]);
}

module.exports = {
  parseUserQuery,
  normalizeCriteria,
  normalizeLodgingType,
  needsClarification,
  generateClarificationPrompt,
  validateParsedCriteria,
};
