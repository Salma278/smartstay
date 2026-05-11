/*
 * - Yhawwel résultats techniques l sharh mafhoum lel user.
 * - Yfasser 3leh result m3ayen tal3, w chnou criteria elli t7asbou.
 * - Y3awen fi transparence mta3 assistant.
 */
"use strict";

const Anthropic = require("@anthropic-ai/sdk");

/**
 * Service: Explanation Generator
 * Generates human-friendly explanations for why each candidate is recommended
 * Uses Claude to create personalized, data-backed explanations
 *
 * Input: Scored candidates with breakdown
 * Output: Same candidates + human-readable explanation for each
 */

const client = new Anthropic({
  apiKey: process.env.ANTHROPIC_API_KEY,
});

/**
 * Generate explanations for top ranked logements
 * @param {array} rankedLogements - Sorted candidates with scores
 * @param {object} userProfile - User profile
 * @param {object} criteria - Search criteria
 * @returns {array} Candidates with generated explanations
 */
async function generateLogementExplanations(
  rankedLogements,
  userProfile,
  criteria
) {
  if (!rankedLogements || rankedLogements.length === 0) {
    return [];
  }

  // Process top 10 only (cost optimization)
  const topLogements = rankedLogements.slice(0, 10);

  const explanations = await Promise.all(
    topLogements.map((logement) =>
      generateLogementExplanation(logement, userProfile, criteria)
    )
  );

  return topLogements.map((logement, index) => ({
    ...logement,
    explanation: explanations[index],
  }));
}

/**
 * Generate explanation for a single logement
 */
async function generateLogementExplanation(logement, userProfile, criteria) {
  const scorePercentage = Math.round(logement.compatibilityScore);
  const scoreEmojis = getScoreEmojis(scorePercentage);

  const explanationPrompt = `
You are a housing recommendation AI. Generate a brief, friendly explanation for why this logement is recommended.

CONTEXT:
- User budget: ${criteria.budget?.max || "Not specified"}DT
- User location preference: ${criteria.location || "Any"}
- Housing type sought: ${criteria.type || "Any"}

LOGEMENT DATA:
- Price: ${logement.price}DT
- Type: ${logement.details}
- Location: ${logement.city || logement.location}
- Available from: ${logement.availableFrom || "Not specified"}
- Furnished: ${logement.isFurnished ? "Yes" : "No"}
- Amenities: ${logement.amenities ? logement.amenities.join(", ") : "None specified"}
- Smoking allowed: ${logement.smokingAllowed ? "Yes" : "No"}
- Pets allowed: ${logement.petsAllowed ? "Yes" : "No"}
- Average review rating: ${getAverageRating(logement.reviews)}/5 (${logement.reviews?.length || 0} reviews)

MATCHING SCORES:
- Budget fit: ${logement.scoreBreakdown?.budget || 0}%
- Distance fit: ${logement.scoreBreakdown?.distance || 0}%
- Preferences fit: ${logement.scoreBreakdown?.preferences || 0}%
- Review quality: ${logement.scoreBreakdown?.reviews || 0}%
- Overall compatibility: ${scorePercentage}%

TASK:
Generate a brief (2-3 sentences max) explanation of why this is a good match, focusing on:
1. Main reason it's recommended
2. Key highlights (price, location, amenities)
3. Any considerations/trade-offs if score < 80

TONE: Friendly, data-backed, encouraging.

RESPONSE FORMAT:
"[Main reason]. [Highlights]. [Considerations if needed]"

Example:
"This studio offers excellent value at 280DT (within budget) and is just 0.8km from the university. It includes WiFi and modern amenities, though it's on a higher floor."

GENERATE NOW:
`;

  try {
    const response = await client.messages.create({
      model: process.env.CLAUDE_MODEL || "claude-opus-4-6",
      max_tokens: 256,
      messages: [
        {
          role: "user",
          content: explanationPrompt,
        },
      ],
    });

    const content = response.content[0];
    if (content.type !== "text") {
      return `Compatible à ${scorePercentage}% avec vos critères.`;
    }

    // Clean up response
    let explanation = content.text.trim();
    // Remove quotes if wrapped
    if (explanation.startsWith('"') && explanation.endsWith('"')) {
      explanation = explanation.slice(1, -1);
    }

    return explanation;
  } catch (error) {
    strapi.log.error("Explanation Generator Error:", error);
    // Fallback explanation
    return `Compatible à ${scorePercentage}% avec vos critères.`;
  }
}

/**
 * Generate explanation for roommate matches
 */
async function generateRoommateExplanations(rankedRoommates, userProfile) {
  if (!rankedRoommates || rankedRoommates.length === 0) {
    return [];
  }

  const topRoommates = rankedRoommates.slice(0, 10);

  const explanations = await Promise.all(
    topRoommates.map((roommate) =>
      generateRoommateExplanation(roommate, userProfile)
    )
  );

  return topRoommates.map((roommate, index) => ({
    ...roommate,
    explanation: explanations[index],
  }));
}

/**
 * Generate explanation for a single roommate
 */
async function generateRoommateExplanation(roommate, userProfile) {
  const scorePercentage = Math.round(roommate.compatibilityScore);
  const scoreEmojis = getScoreEmojis(scorePercentage);

  const explanationPrompt = `
Generate a brief explanation of why this roommate is compatible for colocation.

CURRENT USER:
- Budget: ${userProfile.budget}DT
- Location preference: ${userProfile.preferredLocation}
- Lifestyle: ${userProfile.lifestylePreference || "Flexible"}
- Smoking: ${userProfile.smoking ? "Yes" : "No"}

ROOMMATE:
- Age: ${roommate.age || "Not specified"}
- Budget: ${roommate.budget || "Not specified"}DT
- Location: ${roommate.preferredLocation}
- Lifestyle: ${roommate.lifestylePreference}
- Smoking: ${roommate.smoking ? "Yes" : "No"}
- Joined: ${roommate.createdAt ? getDaysAgo(roommate.createdAt) : "Recently"}

COMPATIBILITY SCORE: ${scorePercentage}%

Generate a 2-3 sentence explanation of compatibility, emphasizing:
1. Main compatibility factor
2. Lifestyle alignment
3. Any considerations

Tone: Encouraging, friendly, data-backed.

Example:
"Great match! You both prefer a quiet lifestyle and have compatible budgets (300-350DT). Both non-smokers and looking for long-term arrangements in the same area."

RESPONSE:
`;

  try {
    const response = await client.messages.create({
      model: process.env.CLAUDE_MODEL || "claude-opus-4-6",
      max_tokens: 256,
      messages: [
        {
          role: "user",
          content: explanationPrompt,
        },
      ],
    });

    const content = response.content[0];
    if (content.type !== "text") {
      return `Compatible à ${scorePercentage}% pour la colocation.`;
    }

    let explanation = content.text.trim();
    if (explanation.startsWith('"') && explanation.endsWith('"')) {
      explanation = explanation.slice(1, -1);
    }

    return explanation;
  } catch (error) {
    strapi.log.error("Roommate Explanation Error:", error);
    return `Compatible à ${scorePercentage}% pour la colocation.`;
  }
}

/**
 * Generate explanation for why search had no results
 */
async function generateNoResultsExplanation(criteria) {
  const explanationPrompt = `
Generate a brief, helpful message explaining why no housing matches the search criteria.

SEARCH CRITERIA:
${JSON.stringify(criteria, null, 2)}

TASK:
- Acknowledge what criteria were specified
- Suggest relaxing one or more criteria
- Be encouraging about alternatives

TONE: Helpful, understanding, solution-focused.

Example:
"No studios under 250DT found near the university. Consider expanding to 300DT or looking 2km further away. We found 8 options in these adjusted ranges!"

RESPONSE (2-3 sentences):
`;

  try {
    const response = await client.messages.create({
      model: process.env.CLAUDE_MODEL || "claude-opus-4-6",
      max_tokens: 150,
      messages: [
        {
          role: "user",
          content: explanationPrompt,
        },
      ],
    });

    const content = response.content[0];
    if (content.type !== "text") {
      return "Aucun logement ne correspond exactement à vos critères. Envisagez d'assouplir votre budget ou votre localisation.";
    }

    return content.text.trim();
  } catch (error) {
    strapi.log.error("No Results Explanation Error:", error);
    return "Aucun logement trouvé avec ces critères. Essayez d'élargir votre recherche.";
  }
}

/**
 * Generate comparison explanation between two logements
 */
async function generateComparisonExplanation(logement1, logement2) {
  const explanationPrompt = `
Compare these two logements and explain which is the better choice and why.

LOGEMENT 1:
- Price: ${logement1.price}DT
- Type: ${logement1.details}
- Location: ${logement1.city}
- Score: ${logement1.compatibilityScore}%
- Rating: ${getAverageRating(logement1.reviews)}/5

LOGEMENT 2:
- Price: ${logement2.price}DT
- Type: ${logement2.details}
- Location: ${logement2.city}
- Score: ${logement2.compatibilityScore}%
- Rating: ${getAverageRating(logement2.reviews)}/5

Generate a brief comparison (2-3 sentences) explaining:
1. Which is better and why
2. Key differences
3. When to choose each

Tone: Objective, helpful.

RESPONSE:
`;

  try {
    const response = await client.messages.create({
      model: process.env.CLAUDE_MODEL || "claude-opus-4-6",
      max_tokens: 256,
      messages: [
        {
          role: "user",
          content: explanationPrompt,
        },
      ],
    });

    const content = response.content[0];
    if (content.type !== "text") {
      return "Le premier logement a un meilleur score de compatibilité.";
    }

    return content.text.trim();
  } catch (error) {
    strapi.log.error("Comparison Explanation Error:", error);
    return "Comparaison indisponible. Consultez les détails de chaque logement.";
  }
}

/**
 * Helper: Get score emojis
 */
function getScoreEmojis(score) {
  if (score >= 90) return "⭐⭐⭐⭐⭐";
  if (score >= 80) return "⭐⭐⭐⭐";
  if (score >= 70) return "⭐⭐⭐";
  if (score >= 60) return "⭐⭐";
  return "⭐";
}

/**
 * Helper: Calculate average review rating
 */
function getAverageRating(reviews) {
  if (!reviews || reviews.length === 0) return "N/A";
  const avg =
    reviews.reduce((sum, r) => sum + (r.rating || 0), 0) / reviews.length;
  return avg.toFixed(1);
}

/**
 * Helper: Get days since creation
 */
function getDaysAgo(date) {
  if (!date) return "Recently";
  const now = new Date();
  const created = new Date(date);
  const days = Math.floor((now - created) / (1000 * 60 * 60 * 24));

  if (days === 0) return "Today";
  if (days === 1) return "Yesterday";
  if (days < 7) return `${days} days ago`;
  if (days < 30) return `${Math.floor(days / 7)} weeks ago`;
  return `${Math.floor(days / 30)} months ago`;
}

module.exports = {
  generateLogementExplanations,
  generateRoommateExplanations,
  generateNoResultsExplanation,
  generateComparisonExplanation,
  generateLogementExplanation,
  generateRoommateExplanation,
};
