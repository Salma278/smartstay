"use strict";

const { SYSTEM_PROMPT } = require("./prompts/system.prompt");
const { generateText } = require("./llm.client");
const { env } = require("../../config/env");
const repo = require("./ai.repository");
const { parseUserIntent } = require("./ai.intent");
const { scoreRoommate } = require("../../utils/scoring");
const { parseQuery } = require("./parser");
const SmartAiService = require("./aiService");

function mapRoommatesWithScores(candidates, criteria, studentProfile) {
  return candidates
    .map((candidate) => {
      const scored = scoreRoommate(candidate, criteria, studentProfile);
      return {
        ...candidate,
        compatibilityScore: scored.score,
        compatibilityBreakdown: scored.breakdown,
        whyRecommended:
          scored.score >= 80
            ? "Profil très compatible pour une colocation stable."
            : "Compatibilité partielle, valider les habitudes de vie.",
      };
    })
    .sort((a, b) => b.compatibilityScore - a.compatibilityScore);
}

async function finalizeWithLlm(userMessage, context) {
  const prompt = [
    SYSTEM_PROMPT,
    `Message utilisateur: ${userMessage}`,
    `Contexte JSON: ${JSON.stringify(context, null, 2)}`,
    "Rédige une réponse finale: reformulation rapide, recommandations utiles, justification concise.",
  ].join("\n\n");

  return generateText({ prompt, temperature: 0.35, maxOutputTokens: 600 });
}

async function chat(userId, payload) {
  const start = Date.now();
  const parsed = parseUserIntent(payload.message);
  const student = await repo.getStudentContext(userId);

  let response;
  if (parsed.intent === "recommend_housing") {
    response = await recommendHousing(userId, {
      query: payload.message,
      ...parsed.criteria,
      city: student.preferred_city || null,
      limit: 5,
    });
  } else if (parsed.intent === "recommend_roommates") {
    response = await recommendRoommates(userId, {
      query: payload.message,
      ...parsed.criteria,
      city: student.preferred_city || null,
      limit: 5,
    });
  } else {
    const assistantText = await finalizeWithLlm(payload.message, {
      user: student,
      note: "Mode chatbot général",
    });
    response = {
      message: assistantText,
      intent: parsed.intent,
      suggestions: [],
    };
  }

  await repo.saveAiLog({
    userId,
    endpoint: "/api/ai/chat",
    requestPayload: payload,
    responsePayload: response,
    modelName: env.llm.provider,
    latencyMs: Date.now() - start,
  });

  return response;
}

async function recommendHousing(userId, payload) {
  const start = Date.now();
  const student = await repo.getStudentContext(userId);
  const parsedFromQuery = parseQuery(payload.query || "", [
    student.preferred_city || "",
  ]);

  const criteria = {
    maxBudget:
      payload.maxBudget ||
      parsedFromQuery.budgetMax ||
      student.budget_max ||
      null,
    city: payload.city || parsedFromQuery.city || student.preferred_city || null,
    housingType: payload.housingType || parsedFromQuery.type || null,
    availableFrom: payload.availableFrom || null,
    maxDistanceKm: payload.maxDistanceKm || null,
    limit: payload.limit || 10,
  };

  const properties = await repo.findProperties({
    ...criteria,
    limit: Math.max(criteria.limit * 4, 40),
  });
  const aiReply = SmartAiService.buildHousingReply({
    properties,
    query: payload.query || "",
    knownCities: [student.preferred_city || ""],
    limit: criteria.limit,
  });
  const top = aiReply.results.map((item) => ({
    ...item,
    relevanceScore: item.score,
    relevanceBreakdown: item.scoreBreakdown,
    whyRecommended: item.relevanceReasons.join(", "),
  }));

  const result = {
    criteriaUsed: { ...criteria, ...aiReply.parsed },
    totalCount: top.length,
    recommendations: top,
    assistantSummary: aiReply.text,
  };

  await repo.saveSearchHistory({
    userId,
    queryText: payload.query || "",
    filters: criteria,
    resultCount: top.length,
  });
  await repo.saveAiLog({
    userId,
    endpoint: "/api/ai/recommend-housing",
    requestPayload: payload,
    responsePayload: result,
    modelName: env.llm.provider,
    latencyMs: Date.now() - start,
  });

  return result;
}

async function recommendRoommates(userId, payload) {
  const start = Date.now();
  const student = await repo.getStudentContext(userId);

  const criteria = {
    city: payload.city || student.preferred_city || null,
    maxBudget: payload.maxBudget || student.budget_max || null,
    preferredGender: payload.preferredGender || null,
    smokingPreference:
      payload.smokingPreference !== undefined ? payload.smokingPreference : student.smoking_preference,
    cleanlinessLevel: payload.cleanlinessLevel || null,
    schedule: payload.schedule || null,
    limit: payload.limit || 10,
  };

  const candidates = await repo.findRoommates(userId, criteria);
  const scored = mapRoommatesWithScores(candidates, criteria, student);
  const top = scored.slice(0, criteria.limit);

  const assistantText = await finalizeWithLlm(payload.query || "Recommandation colocataires", {
    criteria,
    topMatches: top.map((c) => ({
      userId: c.user_id,
      fullName: c.full_name,
      budgetMax: c.budget_max,
      score: c.compatibilityScore,
      smoking: c.smoking,
      gender: c.gender,
      cleanliness: c.cleanliness_level,
      schedule: c.schedule_type,
    })),
  });

  const result = {
    criteriaUsed: criteria,
    totalCount: scored.length,
    matches: top,
    assistantSummary: assistantText,
  };

  await repo.saveSearchHistory({
    userId,
    queryText: payload.query || "",
    filters: criteria,
    resultCount: top.length,
  });
  await repo.saveAiLog({
    userId,
    endpoint: "/api/ai/recommend-roommates",
    requestPayload: payload,
    responsePayload: result,
    modelName: env.llm.provider,
    latencyMs: Date.now() - start,
  });

  return result;
}

async function compareProperties(userId, payload) {
  const start = Date.now();
  const a = await repo.getPropertyById(payload.propertyIdA);
  const b = await repo.getPropertyById(payload.propertyIdB);
  const comparisonReply = SmartAiService.buildComparisonReply({
    propertyA: a,
    propertyB: b,
    query: "compare logements",
  });

  const result = {
    propertyA: {
      ...comparisonReply.comparison.left,
      relevanceScore: comparisonReply.comparison.left.score,
      relevanceBreakdown: comparisonReply.comparison.left.scoreBreakdown,
    },
    propertyB: {
      ...comparisonReply.comparison.right,
      relevanceScore: comparisonReply.comparison.right.score,
      relevanceBreakdown: comparisonReply.comparison.right.scoreBreakdown,
    },
    winner: comparisonReply.comparison.winner.side,
    comparisonReasons: comparisonReply.comparison.reasons,
    assistantSummary: comparisonReply.text,
  };

  await repo.saveAiLog({
    userId,
    endpoint: "/api/ai/compare-properties",
    requestPayload: payload,
    responsePayload: result,
    modelName: env.llm.provider,
    latencyMs: Date.now() - start,
  });

  return result;
}

async function generateMessage(userId, payload) {
  const start = Date.now();
  const student = await repo.getStudentContext(userId);

  const prompt = [
    SYSTEM_PROMPT,
    `Utilisateur: ${student.full_name}`,
    `Type cible: ${payload.targetType}`,
    `Ton: ${payload.tone}`,
    `Contexte: ${payload.context}`,
    "Génère un message prêt à envoyer, en français, clair et poli.",
  ].join("\n\n");

  const message = await generateText({ prompt, temperature: 0.4, maxOutputTokens: 400 });
  const result = { generatedMessage: message };

  await repo.saveAiLog({
    userId,
    endpoint: "/api/ai/generate-message",
    requestPayload: payload,
    responsePayload: result,
    modelName: env.llm.provider,
    latencyMs: Date.now() - start,
  });

  return result;
}

async function analyzeListing(userId, payload) {
  const start = Date.now();
  const property = await repo.getPropertyById(payload.propertyId);
  const reliabilityReply = SmartAiService.buildReliabilityReply({ property });
  const likelySuspicious = reliabilityReply.analysis.status === "suspect";
  const suspicionReasons = reliabilityReply.analysis.reasons;

  const result = {
    propertyId: property.id,
    likelySuspicious,
    reliabilityStatus: reliabilityReply.analysis.status,
    suspicionReasons,
    assistantSummary: reliabilityReply.text,
  };

  await repo.saveAiLog({
    userId,
    endpoint: "/api/ai/analyze-listing",
    requestPayload: payload,
    responsePayload: result,
    modelName: env.llm.provider,
    latencyMs: Date.now() - start,
  });

  return result;
}

async function getRecommendationHistory(userId, payload = {}) {
  return repo.getRecommendationHistory(userId, payload.limit || 20);
}

module.exports = {
  chat,
  recommendHousing,
  recommendRoommates,
  compareProperties,
  generateMessage,
  analyzeListing,
  getRecommendationHistory,
};
