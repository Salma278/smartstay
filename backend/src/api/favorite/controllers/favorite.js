"use strict";

const favoriteService = require("../services/favorite");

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
  async find(ctx) {
    try {
      const result = await favoriteService.find();

      ctx.body = {
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur find favorite", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des favoris");
    }
  },

  async findOne(ctx) {
    try {
      const { id } = ctx.params;
      const result = await favoriteService.findOne(id);

      ctx.body = {
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur findOne favorite", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du favori");
    }
  },

  async create(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await favoriteService.create(user.id, data);

      ctx.body = {
        message: "Favori créé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur create favorite", err);
      ctx.badRequest(err.message || "Erreur lors de la création du favori");
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const result = await favoriteService.delete(user.id, id);

      ctx.body = {
        message: "Favori supprimé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur delete favorite", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression du favori");
    }
  },

  async deleteByLogement(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { logementId } = ctx.params;
      const result = await favoriteService.deleteByLogement(user.id, logementId);

      ctx.body = {
        message: "Favori supprimé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur deleteByLogement favorite", err);
      ctx.badRequest(
        err.message || "Erreur lors de la suppression du favori par logement"
      );
    }
  },

  async getMyFavorites(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await favoriteService.getMyFavorites(user.id);

      ctx.body = {
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur getMyFavorites", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des favoris");
    }
  },
};