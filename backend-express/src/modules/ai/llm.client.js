"use strict";

const { env } = require("../../config/env");
const { logger } = require("../../utils/logger");
const { generateWithGemini } = require("./gemini.client");
const { generateWithLlama } = require("./llama.client");

function buildFallbackText(prompt) {
  const compactPrompt = String(prompt || "").replace(/\s+/g, " ").slice(0, 220);
  return [
    "Je reformule votre besoin et je propose des recommandations sur la base des donnees disponibles.",
    "Je n'ai pas pu contacter le fournisseur IA externe pour enrichir la reponse.",
    `Contexte traite: ${compactPrompt}`,
  ].join(" ");
}

async function generateText({ prompt, temperature = 0.3, maxOutputTokens = 700 }) {
  const provider = String(env.llm.provider || "gemini").toLowerCase();

  try {
    if (provider === "llama") {
      return await generateWithLlama({ prompt, temperature, maxOutputTokens });
    }
    return await generateWithGemini({ prompt, temperature, maxOutputTokens });
  } catch (error) {
    if (!env.llm.allowFallback) {
      throw error;
    }

    logger.error("LLM provider failed, using fallback text", {
      provider,
      message: error.message,
    });

    return buildFallbackText(prompt);
  }
}

module.exports = {
  generateText,
};
