'use strict';

const firebaseAdmin = require('../../../firebase/admin');

const PRESENCE_ONLINE_TTL_MS = 90 * 1000;
const PRESENCE_TABLE = 'user_presence';

let ensurePresenceTablePromise = null;

const toDate = (value) => {
  if (!value) return null;
  const date = value instanceof Date ? value : new Date(value);
  return Number.isNaN(date.getTime()) ? null : date;
};

const isTruthyOnline = (value) =>
  value === true || value === 1 || value === '1' || value === 'true';

const ensurePresenceTable = async () => {
  if (!ensurePresenceTablePromise) {
    ensurePresenceTablePromise = (async () => {
      const knex = strapi.db.connection;
      const exists = await knex.schema.hasTable(PRESENCE_TABLE);
      if (exists) return;

      await knex.schema.createTable(PRESENCE_TABLE, (table) => {
        table.increments('id').primary();
        table.integer('user_id').notNullable().unique().index();
        table.boolean('is_online').notNullable().defaultTo(false).index();
        table.timestamp('last_seen', { useTz: true }).nullable().index();
        table.timestamp('last_activity', { useTz: true }).nullable().index();
        table.timestamp('created_at', { useTz: true }).nullable();
        table.timestamp('updated_at', { useTz: true }).nullable();
      });
    })();
  }

  return ensurePresenceTablePromise;
};

const syncUserRecordPresence = async (
  userId,
  isOnline,
  now,
  { explicitLogout = false } = {}
) => {
  try {
    const data = isOnline
      ? {
          is_online: true,
          last_seen_at: now,
          last_heartbeat_at: now,
        }
      : {
          is_online: false,
          last_seen_at: now,
        };
    if (explicitLogout) {
      data.last_logout_at = now;
    }

    await strapi.db.query('plugin::users-permissions.user').update({
      where: { id: Number(userId) },
      data,
    });
  } catch (error) {
    global.strapi?.log?.warn?.('[Presence Service] User presence sync failed', error);
  }
};

const syncFirebasePresence = async (
  userId,
  isOnline,
  { lastSeenAt = null, lastActivityAt = null } = {}
) => {
  try {
    const db = firebaseAdmin.getFirestore();
    if (!db) return;

    let seenAt = toDate(lastSeenAt);
    let activityAt = toDate(lastActivityAt) || seenAt;

    // Si on n'a pas d'historique, récupérer depuis la table users
    if (!seenAt) {
      try {
        const user = await strapi.db.query('plugin::users-permissions.user').findOne({
          where: { id: Number(userId) },
          select: ['last_seen_at', 'last_heartbeat_at'],
        });
        if (user) {
          seenAt = toDate(user.last_seen_at);
          activityAt = toDate(user.last_heartbeat_at) || seenAt;
        }
      } catch (_) {}
    }

    // Fallback ultime
    seenAt = seenAt || new Date();
    activityAt = activityAt || seenAt;

    const payload = {
      userId: Number(userId),
      isOnline,
      updatedAt: firebaseAdmin.admin.firestore.FieldValue.serverTimestamp(),
      lastSeenAt: seenAt,
      lastActivityAt: activityAt,
    };

    await db
      .collection('presence')
      .doc(String(userId))
      .set(payload, { merge: true });
  } catch (error) {
    global.strapi?.log?.warn?.('[Presence Service] Firebase sync failed', error);
  }
};

/**
 * Service pour gérer la présence en ligne des utilisateurs
 */
module.exports = {
  onlineTtlMs: PRESENCE_ONLINE_TTL_MS,

  /**
   * Marquer un utilisateur comme en ligne (heartbeat)
   * @param {number} userId - ID de l'utilisateur
   * @returns {Promise<Object>} - Présence mise à jour
   */
  async heartbeat(userId) {
    if (!userId) throw new Error('User ID is required');

    const now = new Date();
    
    try {
      await ensurePresenceTable();

      // Chercher la présence existante
      const existing = await strapi.db
        .connection(PRESENCE_TABLE)
        .where('user_id', userId)
        .first();

      if (existing) {
        // Mettre à jour l'activité
        await strapi.db
          .connection(PRESENCE_TABLE)
          .where('user_id', userId)
          .update({
            is_online: true,
            last_activity: now,
            last_seen: now,
            updated_at: now,
          });
      } else {
        // Créer une nouvelle entrée
        await strapi.db
          .connection(PRESENCE_TABLE)
          .insert({
            user_id: userId,
            is_online: true,
            last_activity: now,
            last_seen: now,
            created_at: now,
            updated_at: now,
          });
      }

      await Promise.all([
        syncUserRecordPresence(userId, true, now),
        syncFirebasePresence(userId, true, {
          lastSeenAt: now,
          lastActivityAt: now,
        }),
      ]);

      return {
        userId,
        isOnline: true,
        lastSeen: now,
        lastActivity: now,
        serverNow: now,
      };
    } catch (error) {
      console.error(`[Presence Service] Heartbeat error for user ${userId}:`, error);
      throw error;
    }
  },

  /**
   * Obtenir le statut en ligne d'un utilisateur
   * @param {number} userId - ID de l'utilisateur
   * @returns {Promise<Object>} - {isOnline, lastSeen}
   */
  async getPresence(userId) {
    if (!userId) throw new Error('User ID is required');

    try {
      await ensurePresenceTable();

      const presence = await strapi.db
        .connection(PRESENCE_TABLE)
        .where('user_id', userId)
        .first();

      if (!presence) {
        // Fallback sur l'historique de l'utilisateur
        const user = await strapi.db.query('plugin::users-permissions.user').findOne({
          where: { id: Number(userId) },
          select: ['last_seen_at', 'last_heartbeat_at', 'is_online'],
        });
        return {
          userId,
          isOnline: false,
          lastSeen: user ? toDate(user.last_seen_at) : null,
          lastActivity: user ? toDate(user.last_heartbeat_at) : null,
          serverNow: new Date(),
        };
      }

      // Vérifier si l'utilisateur est toujours en ligne
      const lastActivityTime = toDate(presence.last_activity);
      const currentTime = new Date();
      const timeSinceActivity = lastActivityTime
        ? currentTime - lastActivityTime
        : Number.POSITIVE_INFINITY;
      const isStillOnline = isTruthyOnline(presence.is_online);
      
      let lastSeen = toDate(presence.last_seen) || lastActivityTime;

      if (!lastSeen) {
        const user = await strapi.db.query('plugin::users-permissions.user').findOne({
          where: { id: Number(userId) },
          select: ['last_seen_at'],
        });
        if (user) lastSeen = toDate(user.last_seen_at);
      }

      // Mettre à jour le statut si expiré
      if (presence.is_online && !isStillOnline) {
        await strapi.db
          .connection(PRESENCE_TABLE)
          .where('user_id', userId)
          .update({
            is_online: false,
            updated_at: new Date(),
          });

        await Promise.all([
          syncUserRecordPresence(userId, false, lastSeen || currentTime),
          syncFirebasePresence(userId, false, {
            lastSeenAt: lastSeen || currentTime,
            lastActivityAt: lastActivityTime || lastSeen || currentTime,
          }),
        ]);

        return {
          userId,
          isOnline: false,
          lastSeen: lastSeen || currentTime,
          lastActivity: lastActivityTime,
          serverNow: currentTime,
        };
      }

      return {
        userId,
        isOnline: isStillOnline,
        lastSeen: lastSeen || currentTime,
        lastActivity: lastActivityTime,
        serverNow: currentTime,
      };
    } catch (error) {
      console.error(`[Presence Service] Get presence error for user ${userId}:`, error);
      throw error;
    }
  },

  /**
   * Obtenir la présence de plusieurs utilisateurs
   * @param {array} userIds - Liste des IDs d'utilisateurs
   * @returns {Promise<Array>} - Liste des statuts
   */
  async getPresenceMultiple(userIds) {
    if (!Array.isArray(userIds) || userIds.length === 0) {
      throw new Error('User IDs array is required');
    }

    try {
      await ensurePresenceTable();

      const presences = await strapi.db
        .connection(PRESENCE_TABLE)
        .whereIn('user_id', userIds);

      const presenceMap = {};
      const now = new Date();

      // Remplir la map avec les présences existantes
      presences.forEach((presence) => {
        const lastActivityTime = toDate(presence.last_activity);
        const timeSinceActivity = lastActivityTime
          ? now - lastActivityTime
          : Number.POSITIVE_INFINITY;
        const isStillOnline = isTruthyOnline(presence.is_online);
        const lastSeen = toDate(presence.last_seen) || lastActivityTime;

        presenceMap[presence.user_id] = {
          userId: presence.user_id,
          isOnline: isStillOnline,
          lastSeen,
          lastActivity: lastActivityTime,
          serverNow: now,
        };
      });

      // Ajouter les utilisateurs sans présence
      userIds.forEach((userId) => {
        if (!presenceMap[userId]) {
          presenceMap[userId] = {
            userId,
            isOnline: false,
            lastSeen: null,
            lastActivity: null,
            serverNow: now,
          };
        }
      });

      // Récupérer depuis la table users pour les valeurs manquantes
      const missingUserIds = Object.values(presenceMap)
        .filter((p) => !p.lastSeen)
        .map((p) => p.userId);

      if (missingUserIds.length > 0) {
        try {
          const users = await strapi.db.query('plugin::users-permissions.user').findMany({
            where: { id: { $in: missingUserIds } },
            select: ['id', 'last_seen_at', 'last_heartbeat_at'],
          });

          users.forEach((user) => {
            if (presenceMap[user.id]) {
              presenceMap[user.id].lastSeen = toDate(user.last_seen_at);
              presenceMap[user.id].lastActivity = toDate(user.last_heartbeat_at);
            }
          });
        } catch (_) {}
      }

      // Mettre à jour les statuts expirés dans la BD uniquement s'ils étaient marqués "online" en base
      const expiredUsers = Object.values(presenceMap).filter((p) => {
        const dbPresence = presences.find((dp) => dp.user_id === p.userId);
        return !p.isOnline && dbPresence && isTruthyOnline(dbPresence.is_online);
      });

      if (expiredUsers.length > 0) {
        await strapi.db
          .connection(PRESENCE_TABLE)
          .whereIn('user_id', expiredUsers.map((p) => p.userId))
          .update({
            is_online: false,
            updated_at: now,
          });

        await Promise.all(
          expiredUsers.map((presence) =>
            Promise.all([
              syncUserRecordPresence(presence.userId, false, presence.lastSeen || now),
              syncFirebasePresence(presence.userId, false, {
                lastSeenAt: presence.lastSeen || now,
                lastActivityAt: presence.lastActivity || presence.lastSeen || now,
              }),
            ])
          )
        );
      }

      return Object.values(presenceMap);
    } catch (error) {
      console.error('[Presence Service] Get presence multiple error:', error);
      throw error;
    }
  },

  /**
   * Marquer un utilisateur comme hors ligne
   * @param {number} userId - ID de l'utilisateur
   * @returns {Promise<Object>} - Présence mise à jour
   */
  async setOffline(userId) {
    if (!userId) throw new Error('User ID is required');

    try {
      const now = new Date();
      await ensurePresenceTable();

      const existing = await strapi.db
        .connection(PRESENCE_TABLE)
        .where('user_id', userId)
        .first();
      
      if (existing) {
        await strapi.db
          .connection(PRESENCE_TABLE)
          .where('user_id', userId)
          .update({
            is_online: false,
            last_seen: now,
            updated_at: now,
          });
      } else {
        await strapi.db
          .connection(PRESENCE_TABLE)
          .insert({
            user_id: userId,
            is_online: false,
            last_activity: now,
            last_seen: now,
            created_at: now,
            updated_at: now,
          });
      }

      await Promise.all([
        syncUserRecordPresence(userId, false, now, { explicitLogout: true }),
        syncFirebasePresence(userId, false, {
          lastSeenAt: now,
          lastActivityAt: existing?.last_activity || now,
        }),
      ]);

      return {
        userId,
        isOnline: false,
        lastSeen: now,
        lastActivity: existing?.last_activity || now,
        serverNow: now,
      };
    } catch (error) {
      console.error(`[Presence Service] Set offline error for user ${userId}:`, error);
      throw error;
    }
  },

  /**
   * Nettoyer les anciennes entrées
   * Les utilisateurs inactifs depuis plus de 24h sont supprimés
   * @returns {Promise<number>} - Nombre d'entrées supprimées
   */
  async cleanup() {
    try {
      await ensurePresenceTable();

      const twentyFourHoursAgo = new Date(Date.now() - 24 * 60 * 60 * 1000);

      const result = await strapi.db
        .connection(PRESENCE_TABLE)
        .where('last_activity', '<', twentyFourHoursAgo)
        .delete();

      console.log(`[Presence Service] Cleaned up ${result} old presence records`);
      return result;
    } catch (error) {
      console.error('[Presence Service] Cleanup error:', error);
      throw error;
    }
  },
};
