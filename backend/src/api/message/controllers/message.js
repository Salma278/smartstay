"use strict";

const messageService = require("../services/message");

const parseRequestData = (ctx) => {
  const body = ctx.request.body || {};
  return body?.data !== undefined ? body.data : body;
};

module.exports = {
  async getById(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await messageService.getById(user, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur getById message", err);
      ctx.badRequest(err.message || "Erreur récupération message");
    }
  },

  async update(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await messageService.update(user, ctx.params.id, data);

      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur update message", err);
      ctx.badRequest(err.message || "Erreur modification message");
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await messageService.delete(user, ctx.params.id);
      ctx.body = { message: "Message supprimé", data: result };
    } catch (err) {
      strapi.log.error("Erreur delete message", err);
      ctx.badRequest(err.message || "Erreur suppression message");
    }
  },

  async markAsRead(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await messageService.markAsRead(user, ctx.params.id);
      ctx.body = { message: "Message marqué comme lu", data: result };
    } catch (err) {
      strapi.log.error("Erreur markAsRead message", err);
      ctx.badRequest(err.message || "Erreur marquage message lu");
    }
  },

  async addAttachment(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await messageService.addAttachment(user, ctx.params.id, ctx.request.files);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur addAttachment message", err);
      ctx.badRequest(err.message || "Erreur ajout pièce jointe");
    }
  },

  async removeAttachment(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await messageService.removeAttachment(
        user,
        ctx.params.id,
        ctx.params.attachmentId
      );
      ctx.body = { message: "Pièce jointe supprimée", data: result };
    } catch (err) {
      strapi.log.error("Erreur removeAttachment message", err);
      ctx.badRequest(err.message || "Erreur suppression pièce jointe");
    }
  },

  async reply(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await messageService.reply(user, ctx.params.id, data, ctx.request.files);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur reply message", err);
      ctx.badRequest(err.message || "Erreur réponse message");
    }
  },
};
