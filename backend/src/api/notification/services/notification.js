"use strict";

const firebaseAdmin = require("../../../firebase/admin");

const NOTIFICATION_POPULATE = {
  user: true,
};

const sanitizeTokens = (value) => {
  if (!Array.isArray(value)) return [];
  return value
    .map((item) => String(item || "").trim())
    .filter((item) => item.length >= 20);
};

module.exports = {
  async createNotification(data) {
    const userId = Number(data.userId || data.user);
    const title = data.title;
    const message = data.message;
    const type = data.type;
    const dataRefId = data.dataRefId || null;
    const dataRefType = data.dataRefType || null;
    const priority = data.priority || null;

    if (!userId || !title || !message || !type) {
      throw new Error("Paramètres de notification manquants");
    }

    const notification = await strapi.entityService.create("api::notification.notification", {
      data: {
        user: userId,
        title,
        message,
        type,
        priority,
        dataRefId,
        dataRefType,
        isRead: false,
      },
      populate: NOTIFICATION_POPULATE,
    });

    try {
      await firebaseAdmin.writeNotification(notification.id, {
        recipientId: String(userId),
        recipientName: data.recipientName || null,
        title,
        message,
        type,
        read: false,
        createdAt: firebaseAdmin.admin.firestore.FieldValue.serverTimestamp(),
        reservationId: dataRefId ? String(dataRefId) : null,
      });
    } catch (error) {
      strapi.log.error("Impossible d'écrire la notification dans Firestore", error);
    }

    try {
      const user = await strapi.db.query("plugin::users-permissions.user").findOne({
        where: { id: userId },
        select: ["id", "fcmTokens"],
      });
      const tokens = sanitizeTokens(user?.fcmTokens);
      if (tokens.length) {
        const pushResult = await firebaseAdmin.sendPushToTokens({
          tokens,
          title,
          body: message,
          data: {
            type,
            notificationId: notification.id,
            dataRefId: dataRefId || "",
            dataRefType: dataRefType || "",
          },
        });

        if (pushResult.invalidTokens.length) {
          const validTokens = tokens.filter(
            (item) => !pushResult.invalidTokens.includes(item)
          );
          await strapi.db.query("plugin::users-permissions.user").update({
            where: { id: userId },
            data: { fcmTokens: validTokens },
          });
        }
      }
    } catch (error) {
      strapi.log.warn("Impossible d'envoyer la notification push FCM", error);
    }

    return notification;
  },

  async getMyNotifications(userId, query = {}) {
    const where = {
      user: Number(userId),
    };

    if (query.type) {
      where.type = query.type;
    }

    if (query.isRead !== undefined) {
      where.isRead = String(query.isRead) === "true";
    }

    if (query.priority) {
      where.priority = query.priority;
    }

    if (query.dateFrom || query.dateTo) {
      where.createdAt = {};

      if (query.dateFrom) {
        where.createdAt.$gte = new Date(query.dateFrom).toISOString();
      }

      if (query.dateTo) {
        where.createdAt.$lte = new Date(query.dateTo).toISOString();
      }
    }

    const page = Math.max(Number(query.page) || 1, 1);
    const pageSize = Math.min(Math.max(Number(query.pageSize) || 10, 1), 100);
    const start = (page - 1) * pageSize;
    const sortBy = ["createdAt", "id"].includes(query.sortBy)
      ? query.sortBy
      : "createdAt";
    const sortOrder = query.sortOrder === "asc" ? "asc" : "desc";

    const data = await strapi.db.query("api::notification.notification").findMany({
      where,
      populate: NOTIFICATION_POPULATE,
      orderBy: { [sortBy]: sortOrder },
      start,
      limit: pageSize,
    });

    const total = await strapi.db.query("api::notification.notification").count({
      where,
    });

    return {
      data,
      meta: {
        pagination: {
          page,
          pageSize,
          pageCount: Math.ceil(total / pageSize),
          total,
        },
      },
    };
  },

  async getNotificationById(userId, notificationId) {
    const notification = await strapi.db.query("api::notification.notification").findOne({
      where: {
        id: Number(notificationId),
        user: Number(userId),
      },
      populate: NOTIFICATION_POPULATE,
    });

    if (!notification) {
      throw new Error("Notification introuvable");
    }

    return notification;
  },

  async markAsRead(userId, notificationId) {
    const notification = await this.getNotificationById(userId, notificationId);

    const updated = await strapi.entityService.update("api::notification.notification", notification.id, {
      data: {
        isRead: true,
      },
      populate: NOTIFICATION_POPULATE,
    });

    try {
      await firebaseAdmin.writeNotification(notification.id, { read: true });
    } catch (error) {
      strapi.log.warn("Impossible de synchroniser markAsRead vers Firestore", error);
    }

    return updated;
  },

  async markAllAsRead(userId) {
    const notifications = await strapi.db.query("api::notification.notification").findMany({
      where: {
        user: Number(userId),
        isRead: false,
      },
      populate: NOTIFICATION_POPULATE,
    });

    if (!notifications.length) {
      return {
        userId: Number(userId),
        updatedCount: 0,
      };
    }

    for (const notification of notifications) {
      await strapi.db.query("api::notification.notification").update({
        where: { id: notification.id },
        data: { isRead: true },
      });
      try {
        await firebaseAdmin.writeNotification(notification.id, { read: true });
      } catch (error) {
        strapi.log.warn("Impossible de synchroniser markAllAsRead vers Firestore", error);
      }
    }

    return {
      userId: Number(userId),
      updatedCount: notifications.length,
    };
  },

  async unreadCount(userId) {
    const count = await strapi.db.query("api::notification.notification").count({
      where: {
        user: Number(userId),
        isRead: false,
      },
    });

    return { unreadCount: count };
  },

  async deleteNotification(userId, notificationId) {
    const notification = await this.getNotificationById(userId, notificationId);
    return await strapi.entityService.delete("api::notification.notification", notification.id);
  },

  async clearReadNotifications(userId) {
    const notifications = await strapi.db.query("api::notification.notification").findMany({
      where: {
        user: Number(userId),
        isRead: true,
      },
      populate: NOTIFICATION_POPULATE,
    });

    if (!notifications.length) {
      return {
        userId: Number(userId),
        deletedCount: 0,
      };
    }

    for (const notification of notifications) {
      await strapi.entityService.delete("api::notification.notification", notification.id);
    }

    return {
      userId: Number(userId),
      deletedCount: notifications.length,
    };
  },

  async updatePreferences(userId, preferences) {
    return await strapi.entityService.update("plugin::users-permissions.user", Number(userId), {
      data: {
        notificationPreferences: preferences,
      },
    });
  },

  async getPreferences(userId) {
    const user = await strapi.db.query("plugin::users-permissions.user").findOne({
      where: { id: Number(userId) },
      select: ["notificationPreferences"],
    });

    return { notificationPreferences: user?.notificationPreferences || {} };
  },

  async registerDeviceToken(userId, token) {
    const deviceToken = String(token || "").trim();
    if (deviceToken.length < 20) {
      throw new Error("deviceToken invalide");
    }

    const user = await strapi.db.query("plugin::users-permissions.user").findOne({
      where: { id: Number(userId) },
      select: ["id", "fcmTokens"],
    });
    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const tokens = sanitizeTokens(user.fcmTokens);
    if (!tokens.includes(deviceToken)) {
      tokens.push(deviceToken);
    }

    await strapi.db.query("plugin::users-permissions.user").update({
      where: { id: Number(userId) },
      data: { fcmTokens: tokens },
    });

    return { registered: true, count: tokens.length };
  },

  async unregisterDeviceToken(userId, token) {
    const deviceToken = String(token || "").trim();
    const user = await strapi.db.query("plugin::users-permissions.user").findOne({
      where: { id: Number(userId) },
      select: ["id", "fcmTokens"],
    });
    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const tokens = sanitizeTokens(user.fcmTokens).filter((item) => item !== deviceToken);
    await strapi.db.query("plugin::users-permissions.user").update({
      where: { id: Number(userId) },
      data: { fcmTokens: tokens },
    });

    return { removed: true, count: tokens.length };
  },
};
