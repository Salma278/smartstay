/*
 *
 * - Hédha fichier yjamma3 settings mta3 Claude fi blassa wa7da.
 * - Men hné nbadlou model, timeout, retries, tokens, w options el sécurité.
 * - El faida: ma n3awdouch hardcode fi services, w nsehelou dev/staging/prod.
 */
"use strict";

/**
 * Configuration Claude API pour SmartStay
 */
// paramètres de fonctionnement de l’intégration Claude, pour garder le code propre, flexible et maintenable.

const CLAUDE_CONFIG = {
  // Modèle et capabilities
  model: process.env.CLAUDE_MODEL || "claude-opus-4-6",
  maxTokens: parseInt(process.env.CLAUDE_MAX_TOKENS || "1024"),
  temperature: 0.7,

  // Timeouts et retries
  timeout: parseInt(process.env.CLAUDE_TIMEOUT || "30000"), // 30 secondes
  maxRetries: parseInt(process.env.CLAUDE_MAX_RETRIES || "2"),
  retryDelay: 1000, // 1 secondes initial

  // Rate limiting
  rateLimitWindowMs: 60000, // 1 minute
  rateLimitMax: 100, // max requêtes par minute

  // Behavior
  streaming: process.env.CLAUDE_STREAMING === "true",
  caching: process.env.CLAUDE_CACHING === "true",

  // Modèles alternatifs
  models: {
    fast: "claude-sonnet-4-6", // Pour requêtes rapides
    cheap: "claude-haiku-4-5", // Pour classification/tagging
    smart: "claude-opus-4-6", // Pour tâches complexes
  },

  // System prompts par cas d'usage
  systemPrompts: {
    default: `Tu es un assistant IA spécialisé dans la recherche de logement étudiant, la colocation et la réservation.
Réponds en français, de manière claire, concise, utile et naturelle.
Donne une réponse structurée et exploitable.`,

    advisor: `Tu es un conseiller immobilier expert pour les étudiants.
Aide-les à trouver le meilleur logement selon leur budget et préférences.
Sois empathique et pratique.`,

    analyzer: `Tu es un analyste de données immobilières.
Analyse les avis, prix et tendances du marché.
Fournis des insights basés sur des données.`,

    matcher: `Tu es un expert en colocation compatible.
Trouve les meilleurs matches entre étudiants basés sur le style de vie, budget et localisation.
Explique pourquoi les matches sont bons.`,
  },

  // Retry strategy (exponential backoff)
  retryStrategy: (attempt) => Math.pow(2, attempt) * 1000,
};

/**
 * Valide la configuration Claude
 */
const validateClaudeConfig = () => {
  if (!process.env.ANTHROPIC_API_KEY) {
    throw new Error(
      "ANTHROPIC_API_KEY n'est pas défini. Ajouter à votre .env"
    );
  }

  if (!CLAUDE_CONFIG.maxTokens || CLAUDE_CONFIG.maxTokens < 100) {
    throw new Error("CLAUDE_MAX_TOKENS doit être >= 100");
  }

  if (!CLAUDE_CONFIG.timeout || CLAUDE_CONFIG.timeout < 5000) {
    throw new Error("CLAUDE_TIMEOUT doit être >= 5000ms");
  }
};

/**
 * Obtient la config pour un cas d'usage spécifique
 */
const getConfigForUseCase = (useCase) => {
  const configs = {
    chat: {
      model: CLAUDE_CONFIG.models.smart,
      maxTokens: 1024,
      streaming: true,
    },
    recommendation: {
      model: CLAUDE_CONFIG.models.smart,
      maxTokens: 1024,
      streaming: true,
    },
    analysis: {
      model: CLAUDE_CONFIG.models.smart,
      maxTokens: 2048,
      streaming: false,
    },
    classification: {
      model: CLAUDE_CONFIG.models.cheap,
      maxTokens: 256,
      streaming: false,
    },
  };

  return configs[useCase] || configs.chat;
};

module.exports = {
  CLAUDE_CONFIG,
  validateClaudeConfig,
  getConfigForUseCase,
};
