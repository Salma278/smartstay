"use strict";

const agentIAService = require("../services/agent-ia");

const parseRequestData = (ctx) => {
  try {
    const body = ctx.request.body || {};

    if (body.data !== undefined) {
      if (typeof body.data === "string") {
        return JSON.parse(body.data);
      }

      if (typeof body.data === "object" && body.data !== null) {
        return body.data;
      }
    }

    return body;
  } catch (error) {
    throw new Error("Champ data invalide, JSON attendu");
  }
};

module.exports = {
  async chat(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await agentIAService.chat(user, data);

      ctx.body = {
        message: result.message || "Réponse de l'agent IA",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia chat", err);
      return ctx.badRequest(err.message || "Erreur lors de la requête IA");
    }
  },

  async recommendations(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await agentIAService.recommendations(user, ctx.query);

      ctx.body = {
        message: result.message || "Recommandations générées",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia recommendations", err);
      return ctx.badRequest(err.message || "Erreur récupération des recommandations");
    }
  },

  async matching(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await agentIAService.matching(user, ctx.query);

      ctx.body = {
        message: result.message || "Matching généré",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia matching", err);
      return ctx.badRequest(err.message || "Erreur récupération du matching");
    }
  },

  async generateMessage(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await agentIAService.generateMessage(user, data);

      ctx.body = {
        message: result.message || "Message généré",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia generateMessage", err);
      return ctx.badRequest(err.message || "Erreur génération de message");
    }
  },

  async analyzeReviews(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await agentIAService.analyzeReviews(user, data);

      ctx.body = {
        message: result.message || "Analyse des avis générée",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia analyzeReviews", err);
      return ctx.badRequest(err.message || "Erreur analyse des avis");
    }
  },

  async suggestReservation(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await agentIAService.suggestReservation(user, data);

      ctx.body = {
        message: result.message || "Suggestion de réservation générée",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia suggestReservation", err);
      return ctx.badRequest(err.message || "Erreur suggestion de réservation");
    }
  },

  async explainMatch(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await agentIAService.explainMatch(user, data);

      ctx.body = {
        message: result.message || "Explication de matching générée",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia explainMatch", err);
      return ctx.badRequest(err.message || "Erreur explication du matching");
    }
  },

  /**
   * NEW: Intelligent Search
   * POST /agent-ia/search
   * Parses natural language, filters DB, scores, and explains results
   */
  async search(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const { message, type } = data;

      if (!message || typeof message !== "string") {
        return ctx.badRequest("Message de recherche requis (type: string)");
      }

      const searchType = type || "logement"; // "logement" or "colocation"
      const result = await agentIAService.search(user.id, message, searchType);

      ctx.body = result;
    } catch (err) {
      strapi.log.error("Erreur agent-ia search", err);
      return ctx.badRequest(err.message || "Erreur lors de la recherche intelligente");
    }
  },

  /**
   * NEW: Refine Search
   * POST /agent-ia/refine-search
   * Relaxes criteria to find more options
   */
  async refineSearch(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const { currentCriteria, relaxation } = data;

      if (!currentCriteria || typeof currentCriteria !== "object") {
        return ctx.badRequest("currentCriteria object requis");
      }

      const result = await agentIAService.refineSearch(
        user.id,
        currentCriteria,
        relaxation || {}
      );

      ctx.body = result;
    } catch (err) {
      strapi.log.error("Erreur agent-ia refineSearch", err);
      return ctx.badRequest(err.message || "Erreur lors du raffinage de recherche");
    }
  },
};
