"use strict";

const notificationService = require("../services/notification");

const parseRequestData = (ctx) => {
  const body = ctx.request.body || {};
  return body?.data !== undefined ? body.data : body;
};

module.exports = {
  async list(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const result = await notificationService.getMyNotifications(user.id, ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur list notifications", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des notifications");
    }
  },

  async getById(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const result = await notificationService.getNotificationById(user.id, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur getById notification", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération de la notification");
    }
  },

  async create(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const data = parseRequestData(ctx);
      const result = await notificationService.createNotification(data);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur create notification", err);
      ctx.badRequest(err.message || "Erreur lors de la création de la notification");
    }
  },

  async markAsRead(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const result = await notificationService.markAsRead(user.id, ctx.params.id);
      ctx.body = { message: "Notification marquée comme lue", data: result };
    } catch (err) {
      strapi.log.error("Erreur markAsRead", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour");
    }
  },

  async markAllAsRead(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const result = await notificationService.markAllAsRead(user.id);
      ctx.body = { message: "Toutes les notifications ont été marquées comme lues", data: result };
    } catch (err) {
      strapi.log.error("Erreur markAllAsRead", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour");
    }
  },

  async unreadCount(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const result = await notificationService.unreadCount(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur unreadCount", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du nombre de notifications non lues");
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const result = await notificationService.deleteNotification(user.id, ctx.params.id);
      ctx.body = { message: "Notification supprimée", data: result };
    } catch (err) {
      strapi.log.error("Erreur delete notification", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression de la notification");
    }
  },

  async clearRead(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const result = await notificationService.clearReadNotifications(user.id);
      ctx.body = { message: "Notifications lues supprimées", data: result };
    } catch (err) {
      strapi.log.error("Erreur clearRead notifications", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression des notifications lues");
    }
  },

  async updatePreferences(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const data = parseRequestData(ctx);
      const result = await notificationService.updatePreferences(user.id, data.preferences || data);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur updatePreferences", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour des préférences");
    }
  },

  async getPreferences(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const result = await notificationService.getPreferences(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur getPreferences", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des préférences");
    }
  },

  async registerDeviceToken(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const data = parseRequestData(ctx);
      const token = data?.deviceToken || data?.token;
      const result = await notificationService.registerDeviceToken(user.id, token);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur registerDeviceToken", err);
      ctx.badRequest(err.message || "Erreur lors de l'enregistrement du device token");
    }
  },

  async unregisterDeviceToken(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) return ctx.unauthorized("Utilisateur non connecté");

      const data = parseRequestData(ctx);
      const token = data?.deviceToken || data?.token;
      const result = await notificationService.unregisterDeviceToken(user.id, token);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur unregisterDeviceToken", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression du device token");
    }
  },
};
