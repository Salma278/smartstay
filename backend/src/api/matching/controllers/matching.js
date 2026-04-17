"use strict";

const matchingService = require("../services/matching");

const getCurrentUser = (ctx) => {
  const user = ctx.state.user;
  if (!user || !user.id) {
    ctx.unauthorized("Utilisateur non connecté");
    return null;
  }
  return user;
};

module.exports = {
  async findStudentMatches(ctx) {
    try {
      const user = getCurrentUser(ctx);
      if (!user) return;

      const result = await matchingService.findStudentMatches(user.id, ctx.query);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur matching.findStudentMatches", err);
      ctx.badRequest(err.message || "Erreur lors du matching étudiants");
    }
  },

  async findLogementMatches(ctx) {
    try {
      const user = getCurrentUser(ctx);
      if (!user) return;

      const result = await matchingService.findLogementMatches(user.id, ctx.query);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur matching.findLogementMatches", err);
      ctx.badRequest(err.message || "Erreur lors du matching logements");
    }
  },

  async listMatches(ctx) {
    try {
      const user = getCurrentUser(ctx);
      if (!user) return;

      const result = await matchingService.listMatches(user.id, ctx.query);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur matching.listMatches", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des matchings");
    }
  },

  async acceptMatch(ctx) {
    try {
      const user = getCurrentUser(ctx);
      if (!user) return;

      const result = await matchingService.acceptMatch(user.id, ctx.params.id);
      ctx.body = {
        message: "Match accepté avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur matching.acceptMatch", err);
      ctx.badRequest(err.message || "Erreur lors de l'acceptation du match");
    }
  },

  async rejectMatch(ctx) {
    try {
      const user = getCurrentUser(ctx);
      if (!user) return;

      const result = await matchingService.rejectMatch(user.id, ctx.params.id);
      ctx.body = {
        message: "Match rejeté avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur matching.rejectMatch", err);
      ctx.badRequest(err.message || "Erreur lors du rejet du match");
    }
  },

  async expireMatch(ctx) {
    try {
      const user = getCurrentUser(ctx);
      if (!user) return;

      const result = await matchingService.expireMatch(user.id, ctx.params.id);
      ctx.body = {
        message: "Match expiré avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur matching.expireMatch", err);
      ctx.badRequest(err.message || "Erreur lors de l'expiration du match");
    }
  },
};
