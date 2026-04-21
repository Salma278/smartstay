"use strict";

const { env } = require("../../config/env");
const { AppError } = require("../../utils/appError");

function extractTextFromGeminiResponse(payload) {
  const candidates = payload?.candidates;
  if (!Array.isArray(candidates) || candidates.length === 0) return "";
  const parts = candidates[0]?.content?.parts;
  if (!Array.isArray(parts)) return "";
  return parts.map((p) => p.text || "").join("\n").trim();
}

async function generateWithGemini({ prompt, temperature = 0.3, maxOutputTokens = 700 }) {
  if (!env.gemini.apiKey) {
    throw new AppError("GEMINI_API_KEY non configurée", 500);
  }

  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${env.gemini.model}:generateContent?key=${env.gemini.apiKey}`;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), env.gemini.timeoutMs);

  try {
    const response = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        generationConfig: {
          temperature,
          maxOutputTokens,
        },
        contents: [
          {
            role: "user",
            parts: [{ text: prompt }],
          },
        ],
      }),
      signal: controller.signal,
    });

    const payload = await response.json();

    if (!response.ok) {
      const errorMessage = payload?.error?.message || "Erreur Gemini API";
      throw new AppError(errorMessage, response.status >= 400 && response.status < 500 ? 400 : 502);
    }

    const text = extractTextFromGeminiResponse(payload);
    if (!text) throw new AppError("Réponse Gemini vide", 502);
    return text;
  } catch (error) {
    if (error.name === "AbortError") {
      throw new AppError("Timeout Gemini API", 504);
    }
    if (error instanceof AppError) throw error;
    throw new AppError(`Erreur appel Gemini: ${error.message}`, 502);
  } finally {
    clearTimeout(timeout);
  }
}

module.exports = {
  generateWithGemini,
};
