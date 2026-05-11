/*
 * TUN (Assistant IA - Claude Error Handler):
 * - Centralise gestion erreurs API Claude (timeout, quota, auth...).
 * - Yna9i messages d'erreur w yرجع format موحد لبقية الكود.
 * - Yhel fallback behavior ken service externe t3atal.
 */
"use strict";

/**
 * Traite les erreurs Claude API et retourne un message d'erreur approprié
 */
const handleClaudeError = (error) => {
  if (error.status === 401) {
    return {
      code: "INVALID_API_KEY",
      message: "Clé API Claude invalide. Vérifiez ANTHROPIC_API_KEY.",
      userMessage: "Erreur d'authentification. Contactez l'administrateur.",
    };
  }

  if (error.status === 429) {
    return {
      code: "RATE_LIMITED",
      message: "Limite de requêtes Claude dépassée.",
      userMessage: "Trop de requêtes. Réessayez dans quelques instants.",
      retryAfter: parseInt(error.headers?.["retry-after"] || 60),
    };
  }

  if (error.status === 500) {
    return {
      code: "SERVER_ERROR",
      message: "Erreur serveur Claude API.",
      userMessage: "Erreur serveur. Réessayez plus tard.",
    };
  }

  if (error.code === "ECONNREFUSED" || error.code === "ETIMEDOUT") {
    return {
      code: "CONNECTION_ERROR",
      message: "Impossible de contacter Claude API.",
      userMessage: "Erreur de connexion. Vérifiez votre connexion Internet.",
    };
  }

  return {
    code: "UNKNOWN_ERROR",
    message: error.message || "Erreur inconnue",
    userMessage: "Une erreur s'est produite. Veuillez réessayer.",
  };
};

/**
 * Valide que Claude API est configurée
 */
const validateClaudeConfig = () => {
  if (!process.env.ANTHROPIC_API_KEY) {
    throw new Error(
      "ANTHROPIC_API_KEY n'est pas défini dans les variables d'environnement"
    );
  }
};

module.exports = {
  handleClaudeError,
  validateClaudeConfig,
};
