'use strict';

/**
 * Contrôleur pour gérer la présence en ligne
 */
module.exports = {
  /**
   * POST /api/presence/heartbeat
   * Marquer l'utilisateur comme en ligne
   */
  async heartbeat(ctx) {
    try {
      const userId = ctx.state.user?.id || ctx.request.body?.userId;
      const online = ctx.request.body?.online;

      if (!userId) {
        return ctx.badRequest('User ID is required');
      }

      const presenceService = strapi.service('api::presence.presence');
      const presence = online === false
        ? await presenceService.setOffline(userId)
        : await presenceService.heartbeat(userId);

      ctx.body = {
        success: true,
        data: presence,
      };
    } catch (error) {
      console.error('[Presence Controller] Heartbeat error:', error);
      ctx.throw(500, 'Failed to update presence');
    }
  },

  /**
   * GET /api/presence/:userId
   * Obtenir le statut en ligne d'un utilisateur
   */
  async getPresence(ctx) {
    try {
      const { userId } = ctx.params;

      if (!userId) {
        return ctx.badRequest('User ID is required');
      }

      const presenceService = strapi.service('api::presence.presence');
      const presence = await presenceService.getPresence(Number(userId));

      ctx.body = {
        success: true,
        data: presence,
      };
    } catch (error) {
      console.error('[Presence Controller] Get presence error:', error);
      ctx.throw(500, 'Failed to get presence');
    }
  },

  /**
   * POST /api/presence/batch
   * Obtenir le statut en ligne de plusieurs utilisateurs
   * Body: { userIds: [1, 2, 3] }
   */
  async getPresenceMultiple(ctx) {
    try {
      const { userIds } = ctx.request.body;

      if (!Array.isArray(userIds) || userIds.length === 0) {
        return ctx.badRequest('User IDs array is required');
      }

      const cleanUserIds = Array.from(
        new Set(
          userIds
            .map((id) => Number(id))
            .filter((id) => Number.isInteger(id) && id > 0)
        )
      );

      if (cleanUserIds.length === 0) {
        return ctx.badRequest('User IDs array is invalid');
      }

      const presenceService = strapi.service('api::presence.presence');
      const presences = await presenceService.getPresenceMultiple(cleanUserIds);

      ctx.body = {
        success: true,
        data: presences,
      };
    } catch (error) {
      console.error('[Presence Controller] Get presence multiple error:', error);
      ctx.throw(500, 'Failed to get presences');
    }
  },

  /**
   * POST /api/presence/offline
   * Marquer l'utilisateur comme hors ligne
   */
  async setOffline(ctx) {
    try {
      const userId = ctx.state.user?.id || ctx.request.body?.userId;

      if (!userId) {
        return ctx.badRequest('User ID is required');
      }

      const presenceService = strapi.service('api::presence.presence');
      const presence = await presenceService.setOffline(userId);

      ctx.body = {
        success: true,
        data: presence,
      };
    } catch (error) {
      console.error('[Presence Controller] Set offline error:', error);
      ctx.throw(500, 'Failed to set offline');
    }
  },
};
