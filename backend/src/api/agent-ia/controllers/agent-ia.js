/*
 * - Controller howa wejhet HTTP: yqra request, yvalidate input, w yerja3 response.
 * - Ma fihch business logic kbira: ydelegate kol chay lel service.
 * - Zeda ymassek erreurs bach response tb9a stable lel frontend.
 */
"use strict";

const agentIAService = require("../services/agent-ia");


// parseRequestData t7اول تقرى body b façon flexible:
// - ken frontend ba3th `data` string => nparseiw JSON
// - ken `data` objet => nرجعوه kif ma houa
// - sinon nرجعو body direct
// Hakka controller ynajjem ykhdem m3a formats request مختلفين.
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
  async logMessages(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      strapi.log.info(
        `[AGENT_IA_HISTORY] logMessages request user=${user.id} count=${
          Array.isArray(data.messages) ? data.messages.length : data.message ? 1 : 0
        }`
      );
      const result = await agentIAService.logMessages(user, data);

      ctx.body = {
        message: result.message || "Historique agent IA sauvegardé",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia logMessages", err);
      return ctx.badRequest(err.message || "Erreur sauvegarde historique IA");
    }
  },

  // Endpoint chat général:
  // - y7ot check auth
  // - yb3ath data lel service
  // - ynormalize réponse (reply direct wela {message,data})
  async chat(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await agentIAService.chat(user, data);
      if (result && Object.prototype.hasOwnProperty.call(result, "reply")) {
        ctx.body = result;
        return;
      }

      ctx.body = {
        message: result.message || "Réponse de l'agent IA",
        data: result.data,
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia chat", err);
      return ctx.badRequest(err.message || "Erreur lors de la requête IA");
    }
  },

  // Recommandations personnalisées men service assistant.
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

  // Matching logique entre profil user w offres disponibles.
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

  // Génération message auto (ex: contact owner / réponse courte).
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

  // Analyse sentiment/insights men avis.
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

  // Suggestion scénario réservation selon contexte user.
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

  // Explication "3leh hedha match m3ak".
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

  // Recherche intelligente:
  // - ta5ou phrase naturelle
  // - parser + query + scoring fel service
  // - ترجع résultat جاهز للعرض.
  async search(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const { message, type } = data;

      if (!message || typeof message !== "string") {
        return ctx.badRequest("Message de recherche requis (type: string)");
      }

      // type par défaut: logement (ynajjem zeda يكون colocation)
      const searchType = type || "logement";
      const result = await agentIAService.search(user.id, message, searchType);

      ctx.body = result;
    } catch (err) {
      strapi.log.error("Erreur agent-ia search", err);
      return ctx.badRequest(err.message || "Erreur lors de la recherche intelligente");
    }
  },

  // Raffinage recherche:
  // ken critères 9as7in barcha, service yرخي بعض الشروط
  // bach يطلع options أكثر.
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

  // Directory profils (listing/lookup) pour dashboard ou exploration.
  async profileDirectory(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await agentIAService.profileDirectory(ctx.query || {});
      ctx.body = {
        message: result.message || "Directory profils récupéré",
        data: result.data || {},
      };
    } catch (err) {
      strapi.log.error("Erreur agent-ia profileDirectory", err);
      return ctx.badRequest(err.message || "Erreur récupération des profils");
    }
  },
};
