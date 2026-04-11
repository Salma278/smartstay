"use strict";

const conversationService = require("../services/conversation");

module.exports = {
  async createOrGet(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const data = ctx.request.body.data || ctx.request.body;
      const result = await conversationService.createOrGet(user, data);

      ctx.body = { data: result };
    } catch (err) {
      console.error("Erreur createOrGet conversation", err);
      ctx.badRequest(err.message || "Erreur conversation");
    }
  },

  async getMyConversations(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await conversationService.getMyConversations(user);

      ctx.body = { data: result };
    } catch (err) {
      console.error("Erreur getMyConversations", err);
      ctx.badRequest(err.message || "Erreur récupération conversations");
    }
  },

  async getMessages(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await conversationService.getMessages(
        user,
        ctx.params.id
      );

      ctx.body = { data: result };
    } catch (err) {
      console.error("Erreur getMessages", err);
      ctx.badRequest(err.message || "Erreur récupération messages");
    }
  },

  async sendMessage(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const data = ctx.request.body.data || ctx.request.body;
      const files = ctx.request.files || null;

      const result = await conversationService.sendMessage(
        user,
        ctx.params.id,
        data,
        files
      );

      ctx.body = { data: result };
    } catch (err) {
      console.error("Erreur sendMessage", err);
      ctx.badRequest(err.message || "Erreur envoi message");
    }
  },
};