"use strict";

const universityService = require("../services/university");

const parseRequestData = (ctx) => {
  const body = ctx.request.body || {};
  if (body?.data !== undefined && typeof body.data === "object" && body.data !== null) {
    return body.data;
  }
  return body;
};

module.exports = {
  async grouped(ctx) {
    try {
      const result = await universityService.findGrouped(ctx.query || {});
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur university.grouped", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération groupée des universités");
    }
  },

  async find(ctx) {
    try {
      const result = await universityService.findAll(ctx.query || {});
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur university.find", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des universités");
    }
  },

  async findOne(ctx) {
    try {
      const result = await universityService.findOne(ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur university.findOne", err);
      if ((err.message || "").includes("introuvable")) {
        return ctx.notFound(err.message);
      }
      ctx.badRequest(err.message || "Erreur lors de la récupération de l'université");
    }
  },

  async create(ctx) {
    try {
      const payload = parseRequestData(ctx);
      const result = await universityService.create(payload);
      ctx.body = { message: "Université créée avec succès", data: result };
    } catch (err) {
      strapi.log.error("Erreur university.create", err);
      ctx.badRequest(err.message || "Erreur lors de la création de l'université");
    }
  },
};
