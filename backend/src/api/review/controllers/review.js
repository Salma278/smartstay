"use strict";

const reviewService = require("../services/review");

const parseRequestBody = (ctx) => {
  if (!ctx.request.body) {
    return {};
  }

  if (ctx.request.body.data !== undefined) {
    if (typeof ctx.request.body.data === "string") {
      try {
        return JSON.parse(ctx.request.body.data);
      } catch {
        throw new Error("Corps de requête JSON invalide");
      }
    }

    return ctx.request.body.data;
  }

  return ctx.request.body;
};

module.exports = {
  async find(ctx) {
    try {
      const result = await reviewService.find();
      ctx.body = {
        message: "Liste des avis récupérée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.find", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des avis");
    }
  },

  async findOne(ctx) {
    try {
      const { id } = ctx.params;
      const result = await reviewService.findOne(id);
      ctx.body = {
        message: "Avis récupéré avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.findOne", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération de l'avis");
    }
  },

  async getMyReviews(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reviewService.getMyReviews(user.id);
      ctx.body = {
        message: "Mes avis récupérés avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.getMyReviews", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération de vos avis");
    }
  },

  async getByLogement(ctx) {
    try {
      const { logementId } = ctx.params;
      const result = await reviewService.getByLogement(logementId);
      ctx.body = {
        message: "Avis du logement récupérés avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.getByLogement", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des avis du logement");
    }
  },

  async getByOwner(ctx) {
    try {
      const { ownerId } = ctx.params;
      const result = await reviewService.getByOwner(ownerId);
      ctx.body = {
        message: "Avis du propriétaire récupérés avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.getByOwner", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des avis du propriétaire");
    }
  },

  async getForUser(ctx) {
    try {
      const { userId } = ctx.params;
      const result = await reviewService.getForUser(userId);
      ctx.body = {
        message: "Avis utilisateur récupérés avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.getForUser", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des avis utilisateur");
    }
  },

  async create(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestBody(ctx);
      const result = await reviewService.create(user.id, data);

      ctx.body = {
        message: "Avis créé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.create", err);
      ctx.badRequest(err.message || "Erreur lors de la création de l'avis");
    }
  },

  async update(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const { id } = ctx.params;
      const data = parseRequestBody(ctx);
      const result = await reviewService.update(user.id, id, data);

      ctx.body = {
        message: "Avis mis à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.update", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour de l'avis");
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const { id } = ctx.params;
      const result = await reviewService.delete(user.id, id);

      ctx.body = {
        message: "Avis supprimé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.delete", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression de l'avis");
    }
  },

  async adminDelete(ctx) {
    try {
      const { id } = ctx.params;
      const result = await reviewService.adminDelete(id);

      ctx.body = {
        message: "Avis supprimé par l'administrateur avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur review.adminDelete", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression administrative de l'avis");
    }
  },
};
