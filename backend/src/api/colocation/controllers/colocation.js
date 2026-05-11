"use strict";

const colocationService = require("../services/colocation");

const parseRequestData = (ctx) => {
  try {
    const body = ctx.request.body || {};

    if (body?.data !== undefined) {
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
  async matchColocation(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await colocationService.matchColocation(user.id);
      ctx.body = result;
    } catch (err) {
      strapi.log.error("Erreur matchColocation", err);
      ctx.badRequest(err.message || "Erreur lors du matching colocation");
    }
  },

  async createRequest(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await colocationService.createRequest(user.id, data);

      ctx.body = {
        message: "Demande de colocation créée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur createRequest colocation", err);
      ctx.badRequest(err.message || "Erreur lors de la création de la demande");
    }
  },

  async getMyRequests(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await colocationService.getMyRequests(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur getMyRequests colocation", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération");
    }
  },

  async getReceivedRequests(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await colocationService.getReceivedRequests(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur getReceivedRequests colocation", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération");
    }
  },

  async respondToRequest(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await colocationService.respondToRequest(
        user.id,
        ctx.params.id,
        data
      );

      ctx.body = {
        message: "Réponse à la demande enregistrée",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur respondToRequest colocation", err);
      ctx.badRequest(err.message || "Erreur lors de la réponse");
    }
  },

  async cancelRequest(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await colocationService.cancelRequest(
        user.id,
        ctx.params.id
      );

      ctx.body = {
        message: "Demande annulée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur cancelRequest colocation", err);
      ctx.badRequest(err.message || "Erreur lors de l'annulation");
    }
  },

  async findMatches(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await colocationService.findMatches(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur findMatches colocation", err);
      ctx.badRequest(err.message || "Erreur lors du matching");
    }
  },
};
