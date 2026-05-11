/*
 * TUN (Assistant IA - Claude Streaming):
 * - Utils hedhouma lel streaming response token par token men Claude.
 * - Yhandlou events, chunking, w fermeture stream correctement.
 * - El objectif: UX realtime sans nistannaw réponse كاملة.
 */
"use strict";

const Anthropic = require("@anthropic-ai/sdk");

let claudeClient = null;

const getClaudeClient = () => {
  if (!claudeClient) {
    const apiKey = process.env.ANTHROPIC_API_KEY;
    if (!apiKey) {
      throw new Error("ANTHROPIC_API_KEY n'est pas défini");
    }
    claudeClient = new Anthropic({ apiKey });
  }
  return claudeClient;
};

/**
 * Appelle Claude API avec streaming
 * Utile pour les réponses longues en temps réel
 *
 * @param {string} prompt - Le prompt à envoyer
 * @param {Function} onChunk - Callback appelé à chaque chunk reçu
 * @returns {Promise<string>} - La réponse complète
 */
const callClaudeStream = async (prompt, onChunk = null) => {
  const client = getClaudeClient();
  let fullResponse = "";

  const stream = await client.messages.stream({
    model: "claude-opus-4-6",
    max_tokens: 1024,
    messages: [
      {
        role: "user",
        content: prompt,
      },
    ],
  });

  for await (const chunk of stream) {
    if (
      chunk.type === "content_block_delta" &&
      chunk.delta.type === "text_delta"
    ) {
      const text = chunk.delta.text;
      fullResponse += text;

      // Appeler le callback si fourni
      if (onChunk) {
        onChunk(text);
      }
    }
  }

  return fullResponse;
};

/**
 * Exemple d'utilisation avec Strapi routes
 * Pour utiliser le streaming dans une API REST
 */
const exampleStreamingController = async (ctx) => {
  try {
    const user = ctx.state.user;
    if (!user) return ctx.unauthorized("Non connecté");

    const { message } = ctx.request.body;

    // Configurer les en-têtes pour le streaming
    ctx.type = "text/event-stream";
    ctx.set("Cache-Control", "no-cache");
    ctx.set("Connection", "keep-alive");

    const chunks = [];

    try {
      const fullResponse = await callClaudeStream(message, (chunk) => {
        // Envoyer chaque chunk au client en SSE format
        ctx.res.write(`data: ${JSON.stringify({ text: chunk })}\n\n`);
        chunks.push(chunk);
      });

      // Signal de fin
      ctx.res.write("data: [DONE]\n\n");
      ctx.res.end();

      // Optionnellement, sauvegarder la réponse en base
      // await notificationService.createNotification({...});
    } catch (error) {
      ctx.res.write(`data: ${JSON.stringify({ error: error.message })}\n\n`);
      ctx.res.end();
    }
  } catch (err) {
    strapi.log.error("Erreur streaming Claude", err);
    return ctx.badRequest(err.message);
  }
};

module.exports = {
  callClaudeStream,
  exampleStreamingController,
};
