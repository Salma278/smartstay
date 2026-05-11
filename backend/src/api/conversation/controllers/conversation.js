"use strict";

const conversationService = require("../services/conversation");

const parseRequestData = (ctx) => {
  const body = ctx.request.body || {};
  return body?.data !== undefined ? body.data : body;
};

module.exports = {
  async create(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await conversationService.createConversation(user, data);

      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur create conversation", err);
      ctx.badRequest(err.message || "Erreur création conversation");
    }
  },

  async list(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.listConversations(user, ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur list conversations", err);
      ctx.badRequest(err.message || "Erreur récupération conversations");
    }
  },

  async findOne(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.getConversationById(user, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur findOne conversation", err);
      ctx.badRequest(err.message || "Erreur récupération conversation");
    }
  },

  async getParticipants(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.getParticipants(user, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur getParticipants", err);
      ctx.badRequest(err.message || "Erreur récupération participants");
    }
  },

  async addParticipant(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const userIdToAdd = Number(data?.userId || data?.participantId);

      if (!userIdToAdd) {
        throw new Error("userId requis");
      }

      const result = await conversationService.addParticipant(user, ctx.params.id, userIdToAdd);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur addParticipant", err);
      ctx.badRequest(err.message || "Erreur ajout participant");
    }
  },

  async removeParticipant(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.removeParticipant(
        user,
        ctx.params.id,
        Number(ctx.params.userId)
      );
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur removeParticipant", err);
      ctx.badRequest(err.message || "Erreur suppression participant");
    }
  },

  async archive(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.archiveConversation(user, ctx.params.id);
      ctx.body = { message: "Conversation archivée", data: result };
    } catch (err) {
      strapi.log.error("Erreur archive conversation", err);
      ctx.badRequest(err.message || "Erreur archivage conversation");
    }
  },

  async acceptRequest(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await conversationService.acceptRequest(user, ctx.params.id, data);
      ctx.body = { message: "Demande acceptée", data: result };
    } catch (err) {
      strapi.log.error("Erreur acceptRequest conversation", err);
      ctx.badRequest(err.message || "Erreur acceptation demande");
    }
  },

  async rejectRequest(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const result = await conversationService.rejectRequest(user, ctx.params.id, data);
      ctx.body = { message: "Demande refusée", data: result };
    } catch (err) {
      strapi.log.error("Erreur rejectRequest conversation", err);
      ctx.badRequest(err.message || "Erreur refus demande");
    }
  },

  async unarchive(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.unarchiveConversation(user, ctx.params.id);
      ctx.body = { message: "Conversation désarchivée", data: result };
    } catch (err) {
      strapi.log.error("Erreur unarchive conversation", err);
      ctx.badRequest(err.message || "Erreur désarchivage conversation");
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.deleteConversation(user, ctx.params.id);
      ctx.body = { message: "Conversation supprimée de votre liste", data: result };
    } catch (err) {
      strapi.log.error("Erreur delete conversation", err);
      ctx.badRequest(err.message || "Erreur suppression conversation");
    }
  },

  async getMessages(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.getMessages(user, ctx.params.id, ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur getMessages", err);
      ctx.badRequest(err.message || "Erreur récupération messages");
    }
  },

  async sendMessage(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const files = ctx.request.files || null;
      const result = await conversationService.sendMessage(user, ctx.params.id, data, files);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur sendMessage", err);
      ctx.badRequest(err.message || "Erreur envoi message");
    }
  },

  async markAllMessagesRead(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.markAllMessagesRead(user, ctx.params.id);
      ctx.body = { message: "Tous les messages ont été marqués comme lus", data: result };
    } catch (err) {
      strapi.log.error("Erreur markAllMessagesRead", err);
      ctx.badRequest(err.message || "Erreur marquage des messages comme lus");
    }
  },

  async unreadCount(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.unreadCount(user, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur unreadCount conversation", err);
      ctx.badRequest(err.message || "Erreur récupération nombre de messages non lus");
    }
  },

  async block(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.blockConversation(user, ctx.params.id);
      ctx.body = { message: "Utilisateur bloqué", data: result };
    } catch (err) {
      strapi.log.error("Erreur block conversation", err);
      ctx.badRequest(err.message || "Erreur blocage conversation");
    }
  },

  async unblock(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.unblockConversation(user, ctx.params.id);
      ctx.body = { message: "Utilisateur débloqué", data: result };
    } catch (err) {
      strapi.log.error("Erreur unblock conversation", err);
      ctx.badRequest(err.message || "Erreur déblocage conversation");
    }
  },

  async deleteMessage(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const result = await conversationService.deleteMessage(
        user,
        ctx.params.id,
        ctx.params.messageId
      );
      ctx.body = { message: "Message supprimé", data: result };
    } catch (err) {
      strapi.log.error("Erreur deleteMessage conversation", err);
      ctx.badRequest(err.message || "Erreur suppression message");
    }
  },

  async presenceHeartbeat(ctx) {
    try {
      const user = ctx.state.user;
      if (!user) return ctx.unauthorized("Non connecté");

      const data = parseRequestData(ctx);
      const online = data?.online !== false;

      const presenceService = strapi.service('api::presence.presence');
      const presence = online
        ? await presenceService.heartbeat(user.id)
        : await presenceService.setOffline(user.id);

      ctx.body = {
        data: {
          userId: Number(user.id),
          isOnline: presence.isOnline,
          lastHeartbeatAt: presence.lastActivity ? presence.lastActivity.toISOString() : new Date().toISOString(),
          lastSeenAt: presence.isOnline ? null : (presence.lastSeen ? presence.lastSeen.toISOString() : new Date().toISOString()),
        },
      };
    } catch (err) {
      strapi.log.error("Erreur presenceHeartbeat", err);
      ctx.badRequest(err.message || "Erreur mise à jour présence");
    }
  },
};
