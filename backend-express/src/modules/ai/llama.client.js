"use strict";

const { env } = require("../../config/env");
const { AppError } = require("../../utils/appError");

function extractTextFromLlamaResponse(payload) {
  const choice = payload?.choices?.[0];
  const text = choice?.message?.content || choice?.text || "";
  return String(text || "").trim();
}

async function generateWithLlama({ prompt, temperature = 0.3, maxOutputTokens = 700 }) {
  if (!env.llama.apiKey) {
    throw new AppError("LLAMA_API_KEY non configuree", 500);
  }

  const endpoint = `${env.llama.baseUrl.replace(/\/$/, "")}/chat/completions`;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), env.llama.timeoutMs);

  try {
    const response = await fetch(endpoint, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${env.llama.apiKey}`,
      },
      body: JSON.stringify({
        model: env.llama.model,
        temperature,
        max_tokens: maxOutputTokens,
        messages: [
          {
            role: "user",
            content: prompt,
          },
        ],
      }),
      signal: controller.signal,
    });

    const payload = await response.json();

    if (!response.ok) {
      const errorMessage = payload?.error?.message || "Erreur Llama API";
      throw new AppError(errorMessage, response.status >= 400 && response.status < 500 ? 400 : 502);
    }

    const text = extractTextFromLlamaResponse(payload);
    if (!text) throw new AppError("Reponse Llama vide", 502);
    return text;
  } catch (error) {
    if (error.name === "AbortError") {
      throw new AppError("Timeout Llama API", 504);
    }
    if (error instanceof AppError) throw error;
    throw new AppError(`Erreur appel Llama: ${error.message}`, 502);
  } finally {
    clearTimeout(timeout);
  }
}

module.exports = {
  generateWithLlama,
};
