"use strict";

const USER_ENTITY = "plugin::users-permissions.user";
const OWNER_ENTITY = "api::owner.owner";
const ETUDIANT_ENTITY = "api::etudiant.etudiant";
const LOGEMENT_ENTITY = "api::logement.logement";
const COLOCATION_ENTITY = "api::colocation.colocation";
const CONVERSATION_ENTITY = "api::conversation.conversation";
const MESSAGE_ENTITY = "api::message.message";
const REVIEW_ENTITY = "api::review.review";
const REPORT_ENTITY = "api::report.report";
const NOTIFICATION_ENTITY = "api::notification.notification";
const RESERVATION_ENTITY = "api::reservation.reservation";
const PUBLICATION_ENTITY = "api::publication.publication";

const parseBoolean = (value) => {
  if (typeof value === "boolean") return value;
  if (typeof value === "string") return ["true", "1", "yes"].includes(value.toLowerCase());
  return undefined;
};

const parseNumber = (value) => {
  if (value === undefined || value === null || Number.isNaN(Number(value))) return undefined;
  return Number(value);
};

const buildPagination = (query = {}) => {
  const limit = parseNumber(query._limit) || 25;
  const start = parseNumber(query._start) || 0;
  const orderBy = query._sort || "createdAt:desc";

  return { limit, start, orderBy };
};

const buildMeta = (count, start, limit) => ({
  pagination: {
    pageSize: limit,
    start,
    total: count,
  },
});

const getExistingAttributes = (entityUid) => strapi.contentTypes[entityUid]?.attributes || {};

const filterDataByAttributes = (entityUid, data = {}) => {
  const attributes = getExistingAttributes(entityUid);
  return Object.keys(data).reduce((acc, key) => {
    if (Object.prototype.hasOwnProperty.call(attributes, key)) {
      acc[key] = data[key];
    }
    return acc;
  }, {});
};

const buildSearchFilter = (search, keys = []) => {
  if (!search) return null;
  const query = search.toString().trim();
  if (!query) return null;

  return {
    $or: keys.map((key) => ({ [key]: { $containsi: query } })),
  };
};

const updateEntity = async (entityUid, id, data) => {
  if (strapi.entityService?.update) {
    return await strapi.entityService.update(entityUid, Number(id), { data });
  }

  return await strapi.db.query(entityUid).update({
    where: { id: Number(id) },
    data,
  });
};

module.exports = {
  async getStats() {
    const [
      studentCount,
      ownerCount,
      adminCount,
      logementCount,
      reservationCount,
      reviewCount,
      reportCount,
      approvedLogementCount,
      rejectedLogementCount,
    ] =
      await Promise.all([
        strapi.db.query(USER_ENTITY).count({ where: { user_role: "student" } }),
        strapi.db.query(USER_ENTITY).count({ where: { user_role: "owner" } }),
        strapi.db.query(USER_ENTITY).count({ where: { user_role: "admin" } }),
        strapi.db.query(LOGEMENT_ENTITY).count(),
        strapi.db.query(RESERVATION_ENTITY).count(),
        strapi.db.query(REVIEW_ENTITY).count(),
        strapi.db.query(REPORT_ENTITY).count(),
        strapi.db.query(LOGEMENT_ENTITY).count({ where: { moderationStatus: "approved" } }),
        strapi.db.query(LOGEMENT_ENTITY).count({ where: { moderationStatus: "rejected" } }),
      ]);

    return {
      studentCount,
      ownerCount,
      adminCount,
      logementCount,
      approvedLogementCount,
      rejectedLogementCount,
      reservationCount,
      reviewCount,
      reportCount,
    };
  },

  async getDashboard() {
    const stats = await this.getStats();

    const [
      pendingReportCount,
      recentUsers,
      recentReservations,
      approvedLogements,
      pendingOwnerPublications,
      pendingColocationRequests,
    ] =
      await Promise.all([
        strapi.db.query(REPORT_ENTITY).count({ where: { status: "pending" } }),
        strapi.db.query(USER_ENTITY).findMany({ limit: 5, orderBy: { createdAt: "desc" } }),
        strapi.db.query(RESERVATION_ENTITY).findMany({
          limit: 5,
          orderBy: { createdAt: "desc" },
          populate: ["student", "logement", "logement.owner"],
        }),
        strapi.db.query(LOGEMENT_ENTITY).findMany({
          where: {
            $or: [{ moderationStatus: "approved" }, { moderationStatus: { $null: true } }],
          },
          limit: 5,
          orderBy: { createdAt: "desc" },
          populate: {
            owner: {
              populate: ["user"],
            },
          },
        }),
        strapi.db.query(PUBLICATION_ENTITY).findMany({
          where: { status: "pending" },
          limit: 10,
          orderBy: { createdAt: "desc" },
          populate: {
            owner: {
              populate: ["user"],
            },
            images: true,
          },
        }),
        strapi.db.query(COLOCATION_ENTITY).findMany({
          where: { status: "pending" },
          limit: 5,
          orderBy: { createdAt: "desc" },
          populate: ["requester", "receiver", "logement"],
        }),
      ]);

    return {
      ...stats,
      pendingReportCount,
      recentUsers,
      recentReservations,
      recentLogements: approvedLogements,
      pendingOwnerPublications,
      pendingColocationRequests,
    };
  },

  async getUsers(query = {}) {
    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.user_role) where.user_role = query.user_role;
    if (query.blocked !== undefined) {
      const blocked = parseBoolean(query.blocked);
      if (blocked !== undefined) where.blocked = blocked;
    }
    if (query.confirmed !== undefined) {
      const confirmed = parseBoolean(query.confirmed);
      if (confirmed !== undefined) where.confirmed = confirmed;
    }

    if (query.search) {
      Object.assign(where, buildSearchFilter(query.search, ["username", "email", "firstName", "lastName"]) || {});
    }

    const total = await strapi.db.query(USER_ENTITY).count({ where });
    const data = await strapi.db.query(USER_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: ["role"],
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async getUser(userId) {
    const user = await strapi.db.query(USER_ENTITY).findOne({
      where: { id: Number(userId) },
      populate: ["role", "notifications", "owner", "etudiant"],
    });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    return user;
  },

  async createUser(data) {
    if (!data.password) {
      throw new Error("Le mot de passe est requis pour créer un utilisateur");
    }

    const payload = {
      provider: "local",
      confirmed: data.confirmed !== undefined ? !!data.confirmed : true,
      blocked: data.blocked !== undefined ? !!data.blocked : false,
      ...data,
    };

    return await strapi.entityService.create(USER_ENTITY, {
      data: payload,
    });
  },

  async updateUser(userId, data) {
    const payload = filterDataByAttributes(USER_ENTITY, data);
    if (Object.keys(payload).length === 0) {
      throw new Error("Aucune donnée valide fournie pour la mise à jour");
    }

    const user = await strapi.entityService.update(USER_ENTITY, Number(userId), {
      data: payload,
    });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    return user;
  },

  async deleteUser(userId) {
    const user = await strapi.db.query(USER_ENTITY).findOne({ where: { id: Number(userId) } });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const student = await strapi.db.query(ETUDIANT_ENTITY).findOne({ where: { user: Number(userId) } });
    if (student) {
      await strapi.entityService.delete(ETUDIANT_ENTITY, student.id);
    }

    const ownerProfile = await strapi.db.query(OWNER_ENTITY).findOne({ where: { user: Number(userId) } });
    if (ownerProfile) {
      await strapi.entityService.delete(OWNER_ENTITY, ownerProfile.id);
    }

    return await strapi.entityService.delete(USER_ENTITY, Number(userId));
  },

  async setUserBlocked(userId, blocked) {
    const user = await strapi.db.query(USER_ENTITY).findOne({
      where: { id: Number(userId) },
    });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    if (user.user_role === "admin") {
      throw new Error("Impossible de bloquer ou débloquer un administrateur");
    }

    return await updateEntity(USER_ENTITY, userId, { blocked: !!blocked });
  },

  async verifyOwner(userId, verified) {
    let ownerProfile = await strapi.db.query(OWNER_ENTITY).findOne({ where: { user: Number(userId) } });

    if (!ownerProfile) {
      ownerProfile = await strapi.db.query(OWNER_ENTITY).findOne({ where: { id: Number(userId) } });
    }

    if (!ownerProfile) {
      throw new Error("Profil propriétaire introuvable");
    }

    return await strapi.entityService.update(OWNER_ENTITY, ownerProfile.id, {
      data: { verified: !!verified },
    });
  },

  async getLogements(query = {}) {
    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.city) where.city = query.city;
    if (query.details) where.details = query.details;
    if (query.owner) where.owner = Number(query.owner);
    if (query.moderationStatus) where.moderationStatus = query.moderationStatus;
    if (query.availableNow !== undefined) {
      const availableNow = parseBoolean(query.availableNow);
      if (availableNow !== undefined) where.availableNow = availableNow;
    }

    if (query.search) {
      Object.assign(where, buildSearchFilter(query.search, ["title", "description", "city", "location"]) || {});
    }

    const total = await strapi.db.query(LOGEMENT_ENTITY).count({ where });
    const data = await strapi.db.query(LOGEMENT_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: {
        owner: {
          populate: ["user"],
        },
        reviews: true,
        reservations: true,
      },
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async getLogement(logementId) {
    const logement = await strapi.db.query(LOGEMENT_ENTITY).findOne({
      where: { id: Number(logementId) },
      populate: ["owner.user", "reviews", "reservations", "favorites"],
    });

    if (!logement) {
      throw new Error("Logement introuvable");
    }

    return logement;
  },

  async updateLogement(logementId, data) {
    const payload = filterDataByAttributes(LOGEMENT_ENTITY, data);
    if (Object.keys(payload).length === 0) {
      throw new Error("Aucune donnée valide fournie pour la mise à jour");
    }

    const logement = await strapi.entityService.update(LOGEMENT_ENTITY, Number(logementId), {
      data: payload,
    });

    if (!logement) {
      throw new Error("Logement introuvable");
    }

    return logement;
  },

  async deleteLogement(logementId) {
    const logement = await strapi.db.query(LOGEMENT_ENTITY).findOne({ where: { id: Number(logementId) } });

    if (!logement) {
      throw new Error("Logement introuvable");
    }

    return await strapi.entityService.delete(LOGEMENT_ENTITY, Number(logementId));
  },

  async validateLogement(logementId, approved, reason) {
    const publication = await strapi.db.query(PUBLICATION_ENTITY).findOne({
      where: { id: Number(logementId) },
      populate: ["owner.user", "images"],
    });

    if (!publication) {
      throw new Error("Demande de publication introuvable");
    }

    let createdLogement = null;

    if (approved) {
      createdLogement = await strapi.entityService.create(LOGEMENT_ENTITY, {
        data: {
          title: publication.title,
          description: publication.description,
          price: publication.price,
          location: publication.location,
          details: publication.details,
          rooms: publication.rooms,
          latitude: publication.latitude,
          longitude: publication.longitude,
          address: publication.address,
          city: publication.city,
          availableFrom: publication.availableFrom,
          availableTo: publication.availableTo,
          owner: publication.owner?.id || publication.owner,
          preferredGender: publication.preferredGender,
          smokingAllowed: publication.smokingAllowed,
          petsAllowed: publication.petsAllowed,
          cleanlinessLevel: publication.cleanlinessLevel,
          durationPreference: publication.durationPreference,
          availableNow: publication.availableNow,
          moderationStatus: "approved",
          adminComment: null,
          images: Array.isArray(publication.images)
            ? publication.images.map((image) => image.id)
            : [],
        },
      });
    }

    await strapi.entityService.delete(PUBLICATION_ENTITY, Number(logementId));

    const ownerUserId =
      publication.owner?.user?.id || publication.owner?.user || null;
    const refId = approved ? Number(createdLogement?.id || 0) : Number(logementId);
    const refType = approved ? "logement" : "publication";

    const notificationPayload = {
      title: approved ? "Logement validé" : "Publication refusée",
      message: approved
        ? "Votre logement a été validé par l'administration."
        : `Votre demande de publication a été refusée par l'administration. Raison: ${reason}`,
      type: approved ? "LOGEMENT_APPROVED" : "LOGEMENT_REJECTED",
      priority: "high",
      dataRefId: refId,
      dataRefType: refType,
    };

    if (ownerUserId) {
      notificationPayload.user = Number(ownerUserId);
    }

    await strapi.entityService.create(NOTIFICATION_ENTITY, { data: notificationPayload });

    return approved ? createdLogement : { id: Number(logementId), status: "rejected" };
  },

  async getLegacyLogement(logementId) {
    const logement = await strapi.db.query(LOGEMENT_ENTITY).findOne({
      where: { id: Number(logementId) },
      populate: ["owner.user"],
    });

    if (!logement) {
      throw new Error("Logement introuvable");
    }

    return logement;
  },

  async getColocationRequests(query = {}) {
    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.status) where.status = query.status;
    if (query.requester) where.requester = Number(query.requester);
    if (query.receiver) where.receiver = Number(query.receiver);

    const total = await strapi.db.query(COLOCATION_ENTITY).count({ where });
    const data = await strapi.db.query(COLOCATION_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: ["requester", "receiver", "logement"],
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async deleteColocationRequest(requestId) {
    const request = await strapi.db.query(COLOCATION_ENTITY).findOne({ where: { id: Number(requestId) } });

    if (!request) {
      throw new Error("Demande de colocation introuvable");
    }

    return await strapi.entityService.delete(COLOCATION_ENTITY, Number(requestId));
  },

  async getConversations(query = {}) {
    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.student) where.student = Number(query.student);
    if (query.owner) where.owner = Number(query.owner);
    if (query.logement) where.logement = Number(query.logement);

    const total = await strapi.db.query(CONVERSATION_ENTITY).count({ where });
    const data = await strapi.db.query(CONVERSATION_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: ["student", "owner", "logement", "participants"],
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async deleteMessage(messageId) {
    const message = await strapi.db.query(MESSAGE_ENTITY).findOne({ where: { id: Number(messageId) } });

    if (!message) {
      throw new Error("Message introuvable");
    }

    return await strapi.entityService.delete(MESSAGE_ENTITY, Number(messageId));
  },

  async getReviews(query = {}) {
    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.rating) where.rating = parseNumber(query.rating);
    if (query.logement) where.logement = Number(query.logement);
    if (query.etudiant) where.etudiant = Number(query.etudiant);

    const total = await strapi.db.query(REVIEW_ENTITY).count({ where });
    const data = await strapi.db.query(REVIEW_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: ["etudiant", "logement", "reservation"],
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async deleteReview(reviewId) {
    const review = await strapi.db.query(REVIEW_ENTITY).findOne({ where: { id: Number(reviewId) } });

    if (!review) {
      throw new Error("Avis introuvable");
    }

    return await strapi.entityService.delete(REVIEW_ENTITY, Number(reviewId));
  },

  async getReports(query = {}) {
    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.status) where.status = query.status;
    if (query.type) where.type = query.type;
    if (query.reported_user) where.reported_user = Number(query.reported_user);
    if (query.search) {
      Object.assign(where, buildSearchFilter(query.search, ["title", "reason"]) || {});
    }

    const total = await strapi.db.query(REPORT_ENTITY).count({ where });
    const data = await strapi.db.query(REPORT_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: ["reported_user", "reported_by", "logement", "conversation", "message"],
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async resolveReport(reportId) {
    const report = await strapi.db.query(REPORT_ENTITY).findOne({ where: { id: Number(reportId) } });

    if (!report) {
      throw new Error("Signalement introuvable");
    }

    return await strapi.entityService.update(REPORT_ENTITY, Number(reportId), {
      data: { status: "resolved" },
    });
  },

  async closeReport(reportId) {
    const report = await strapi.db.query(REPORT_ENTITY).findOne({ where: { id: Number(reportId) } });

    if (!report) {
      throw new Error("Signalement introuvable");
    }

    return await strapi.entityService.update(REPORT_ENTITY, Number(reportId), {
      data: { status: "rejected" },
    });
  },

  async getAgentIAInteractions(query = {}) {
    const { limit, start, orderBy } = buildPagination(query);
    const where = { dataRefType: "agent-ia" };

    if (query.user) where.user = Number(query.user);
    if (query.type) where.type = query.type;

    const total = await strapi.db.query(NOTIFICATION_ENTITY).count({ where });
    const data = await strapi.db.query(NOTIFICATION_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: ["user"],
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async getSettings() {
    const pluginConfig = strapi.config.get("plugin.agent-ia", {});
    let storeSettings = {};

    try {
      const store = strapi.store({ type: "plugin", name: "agent-ia", key: "settings" });
      if (store && typeof store.get === "function") {
        storeSettings = (await store.get()) || {};
      }
    } catch (err) {
      strapi.log.warn("Impossible de lire les paramètres du plugin agent-ia", err);
    }

    return {
      env: {
        geminiApiKeyConfigured: Boolean(process.env.GEMINI_API_KEY),
        firebaseConfigured: Boolean(process.env.FIREBASE_PROJECT_ID || process.env.FIREBASE_PRIVATE_KEY),
        serverUrl: strapi.config.get("server.url") || null,
      },
      plugin: pluginConfig,
      store: storeSettings,
    };
  },
};
