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
      const user = ctx.state.user;
      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await favoriteService.getFavorites(user.id, ctx.query);

      ctx.body = {
        data: result.data,
        meta: result.meta,
      };
    } catch (err) {
      strapi.log.error("Erreur list favorites", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des favoris");
    }
  },

  async findOne(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const result = await favoriteService.getFavoriteById(user.id, id);

      ctx.body = {
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur get favorite", err);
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
      const result = await favoriteService.createFavorite(user.id, data);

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
      const result = await favoriteService.deleteFavoriteById(user.id, id);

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

  async check(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { logementId } = ctx.params;
      const result = await favoriteService.checkFavorite(user.id, logementId);

      ctx.body = {
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur check favorite", err);
      ctx.badRequest(err.message || "Erreur lors de la vérification du favori");
    }
  },

  async count(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await favoriteService.countFavorites(user.id, ctx.query);

      ctx.body = {
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur count favorite", err);
      ctx.badRequest(err.message || "Erreur lors du comptage des favoris");
    }
  },

  async clear(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await favoriteService.clearFavorites(user.id);

      ctx.body = {
        message: "Favoris vidés avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur clear favorites", err);
      ctx.badRequest(err.message || "Erreur lors du vidage des favoris");
    }
  },
};