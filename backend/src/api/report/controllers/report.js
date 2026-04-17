"use strict";

const reportService = require("../services/report");

const parseRequestBody = (ctx) => {
  if (!ctx.request.body) {
    return {};
  }

  const body = ctx.request.body.data !== undefined ? ctx.request.body.data : ctx.request.body;

  if (typeof body === "string") {
    try {
      return JSON.parse(body);
    } catch {
      throw new Error("Corps de requête JSON invalide");
    }
  }

  if (typeof body === "object" && body !== null) {
    return body;
  }

  return {};
};

module.exports = {
  async create(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestBody(ctx);
      const result = await reportService.create(user.id, data);

      ctx.body = {
        message: "Signalement créé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.create", err);
      ctx.badRequest(err.message || "Erreur lors de la création du signalement");
    }
  },

  async myReports(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reportService.getMyReports(user.id);
      ctx.body = {
        message: "Mes signalements récupérés avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.myReports", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération de vos signalements");
    }
  },

  async findOne(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const { id } = ctx.params;
      const result = await reportService.findOne(id, user);
      ctx.body = {
        message: "Signalement récupéré avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.findOne", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du signalement");
    }
  },

  async findOneAdmin(ctx) {
    try {
      const { id } = ctx.params;
      const result = await reportService.findOneAdmin(id);
      ctx.body = {
        message: "Signalement administrateur récupéré avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.findOneAdmin", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du signalement administrateur");
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const { id } = ctx.params;
      const result = await reportService.delete(user.id, id);
      ctx.body = {
        message: "Signalement supprimé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.delete", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression du signalement");
    }
  },

  async find(ctx) {
    try {
      const result = await reportService.find();
      ctx.body = {
        message: "Tous les signalements récupérés avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.find", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des signalements");
    }
  },

  async updateStatus(ctx) {
    try {
      const { id } = ctx.params;
      const data = parseRequestBody(ctx);
      const result = await reportService.updateStatus(id, data);
      ctx.body = {
        message: "Statut du signalement mis à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.updateStatus", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour du statut");
    }
  },

  async resolve(ctx) {
    try {
      const { id } = ctx.params;
      const data = parseRequestBody(ctx);
      const result = await reportService.resolve(id, data);
      ctx.body = {
        message: "Signalement résolu avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.resolve", err);
      ctx.badRequest(err.message || "Erreur lors de la résolution du signalement");
    }
  },

  async adminDelete(ctx) {
    try {
      const { id } = ctx.params;
      const result = await reportService.adminDelete(id);
      ctx.body = {
        message: "Signalement supprimé par l’administrateur avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur report.adminDelete", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression administrative du signalement");
    }
  },
};
