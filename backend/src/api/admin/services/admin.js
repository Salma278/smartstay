"use strict";
const fs = require("fs/promises");
const path = require("path");
const crypto = require("crypto");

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
const FAVORITE_ENTITY = "api::favorite.favorite";
const ADMIN_LOG_ENTITY = "api::admin-log.admin-log";

const parseBoolean = (value) => {
  if (typeof value === "boolean") return value;
  if (typeof value === "string") return ["true", "1", "yes"].includes(value.toLowerCase());
  return undefined;
};

const parseNumber = (value) => {
  if (value === undefined || value === null || Number.isNaN(Number(value))) return undefined;
  return Number(value);
};

const parseOrderBy = (rawSort) => {
  if (!rawSort) return { createdAt: "desc" };
  if (typeof rawSort === "object" && !Array.isArray(rawSort)) return rawSort;

  const sortText = String(rawSort).trim();
  if (!sortText) return { createdAt: "desc" };

  const [fieldPart, directionPart] = sortText.split(":");
  const field = (fieldPart || "createdAt").trim();
  const direction = (directionPart || "desc").trim().toLowerCase() === "asc" ? "asc" : "desc";

  return { [field]: direction };
};

const buildPagination = (query = {}) => {
  const limit = parseNumber(query._limit) || 25;
  const start = parseNumber(query._start) || 0;
  const orderBy = parseOrderBy(query._sort);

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

const sanitizeAuditDetails = (value) => {
  try {
    if (!value || typeof value !== "object") return {};
    const cloned = JSON.parse(JSON.stringify(value));
    if (cloned.password) cloned.password = "[REDACTED]";
    if (cloned.token) cloned.token = "[REDACTED]";
    if (cloned.authorization) cloned.authorization = "[REDACTED]";
    return cloned;
  } catch (err) {
    return {};
  }
};

const createLocalMediaFromBase64 = async ({ buffer, fileName, mimeType }) => {
  const uploadsDir = path.join(strapi.dirs.app.root, "public", "uploads");
  await fs.mkdir(uploadsDir, { recursive: true });

  const safeBaseName = path
    .basename(fileName, path.extname(fileName))
    .replace(/[^a-zA-Z0-9_-]+/g, "_")
    .replace(/^_+|_+$/g, "") || "logement";
  const ext = path.extname(fileName) || ".png";
  const hash = `${safeBaseName}_${crypto.randomBytes(8).toString("hex")}`;
  const storedFileName = `${hash}${ext}`;
  const storedPath = path.join(uploadsDir, storedFileName);

  await fs.writeFile(storedPath, buffer);

  const now = new Date();
  const fileRecord = {
    document_id: crypto.randomUUID(),
    name: fileName,
    hash,
    ext,
    mime: mimeType,
    size: Number((buffer.length / 1000).toFixed(2)),
    url: `/uploads/${storedFileName}`,
    provider: "local",
    folder_path: "/",
    created_at: now,
    updated_at: now,
    published_at: now,
  };

  const insertResult = await strapi.db.connection("files").insert(fileRecord);
  const fileId = Array.isArray(insertResult) ? insertResult[0] : insertResult;
  return Number(fileId);
};

const attachMediaFiles = async ({ fileIds, relatedId, relatedType, field }) => {
  if (!fileIds.length) return;

  for (let index = 0; index < fileIds.length; index += 1) {
    await strapi.db.connection("files_related_mph").insert({
      file_id: Number(fileIds[index]),
      related_id: Number(relatedId),
      related_type: relatedType,
      field,
      order: index + 1,
    });
  }
};

const uploadLogementImagesFromBase64 = async (logementId, imagesBase64) => {
  if (!Array.isArray(imagesBase64) || !imagesBase64.length) {
    return [];
  }

  const fileIds = [];

  for (const image of imagesBase64) {
    const imageBase64 = String(image?.imageBase64 || "").trim();
    if (!imageBase64) continue;

    const fileName = String(image?.fileName || "logement.png").trim() || "logement.png";
    const mimeType = String(image?.mimeType || "image/png").trim() || "image/png";
    const cleanedBase64 = imageBase64.replace(/^data:[^;]+;base64,/, "");
    const buffer = Buffer.from(cleanedBase64, "base64");
    if (!buffer.length) continue;

    const fileId = await createLocalMediaFromBase64({ buffer, fileName, mimeType });
    fileIds.push(fileId);
  }

  await attachMediaFiles({
    fileIds,
    relatedId: logementId,
    relatedType: LOGEMENT_ENTITY,
    field: "images",
  });

  return fileIds;
};

module.exports = {
  async logAdminAction({
    adminUserId,
    action,
    targetType,
    targetId,
    status = "success",
    ipAddress = null,
    userAgent = null,
    details = {},
  }) {
    try {
      if (!adminUserId || !action) return null;

      return await strapi.entityService.create(ADMIN_LOG_ENTITY, {
        data: {
          adminUser: Number(adminUserId),
          action: String(action),
          targetType: targetType ? String(targetType) : null,
          targetId: targetId !== undefined && targetId !== null ? String(targetId) : null,
          status: status === "failed" ? "failed" : "success",
          ipAddress: ipAddress ? String(ipAddress).slice(0, 120) : null,
          userAgent: userAgent ? String(userAgent).slice(0, 350) : null,
          details: sanitizeAuditDetails(details),
        },
      });
    } catch (err) {
      strapi.log.warn("Impossible d'enregistrer un admin-log", {
        message: err?.message,
        action,
        targetType,
        targetId,
      });
      return null;
    }
  },

  async getAuditLogs(query = {}) {
    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.status) where.status = String(query.status);
    if (query.action) where.action = { $containsi: String(query.action) };
    if (query.targetType) where.targetType = String(query.targetType);
    if (query.adminUser) where.adminUser = Number(query.adminUser);

    const total = await strapi.db.query(ADMIN_LOG_ENTITY).count({ where });
    const data = await strapi.db.query(ADMIN_LOG_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: {
        adminUser: {
          fields: ["id", "username", "email", "user_role"],
        },
      },
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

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

  async deleteUser(userId, options = {}) {
    const targetUserId = Number(userId);
    const actorUserId = Number(options?.actorUserId || 0);

    const user = await strapi.db.query(USER_ENTITY).findOne({ where: { id: targetUserId } });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    if (actorUserId > 0 && actorUserId === targetUserId) {
      throw new Error("Suppression de votre propre compte admin interdite");
    }

    if (user.user_role === "admin") {
      const adminCount = await strapi.db.query(USER_ENTITY).count({
        where: { user_role: "admin" },
      });
      if (adminCount <= 1) {
        throw new Error("Impossible de supprimer le dernier compte administrateur");
      }
    }

    const student = await strapi.db.query(ETUDIANT_ENTITY).findOne({ where: { user: targetUserId } });
    const ownerProfile = await strapi.db.query(OWNER_ENTITY).findOne({ where: { user: targetUserId } });

    await strapi.db.query(FAVORITE_ENTITY).deleteMany({ where: { user: targetUserId } }).catch(() => {});
    await strapi.db.query(NOTIFICATION_ENTITY).deleteMany({ where: { user: targetUserId } }).catch(() => {});
    await strapi.db.query(REPORT_ENTITY).deleteMany({ where: { reported_by: targetUserId } }).catch(() => {});
    await strapi.db.query(REPORT_ENTITY).deleteMany({ where: { reported_user: targetUserId } }).catch(() => {});
    await strapi.db.query(MESSAGE_ENTITY).deleteMany({ where: { sender: targetUserId } }).catch(() => {});
    await strapi.db.query(REVIEW_ENTITY).deleteMany({ where: { users_permissions_user: targetUserId } }).catch(() => {});
    await strapi.db.query(REVIEW_ENTITY).deleteMany({ where: { reviewedUser: targetUserId } }).catch(() => {});

    const userConversations = await strapi.db.query(CONVERSATION_ENTITY).findMany({
      where: {
        $or: [{ student: targetUserId }, { owner: targetUserId }],
      },
      select: ["id"],
    });

    const conversationIds = userConversations.map((item) => Number(item.id)).filter(Boolean);
    if (conversationIds.length) {
      for (const conversationId of conversationIds) {
        await strapi.db.query(MESSAGE_ENTITY).deleteMany({
          where: { conversation: conversationId },
        }).catch(() => {});
      }
      await strapi.db.query(CONVERSATION_ENTITY).deleteMany({
        where: { id: { $in: conversationIds } },
      }).catch(() => {});
    }

    if (student) {
      await strapi.db.query(COLOCATION_ENTITY).deleteMany({ where: { requester: student.id } }).catch(() => {});
      await strapi.db.query(COLOCATION_ENTITY).deleteMany({ where: { receiver: student.id } }).catch(() => {});
      await strapi.db.query(RESERVATION_ENTITY).deleteMany({ where: { student: student.id } }).catch(() => {});
      await strapi.db.query(REVIEW_ENTITY).deleteMany({ where: { etudiant: student.id } }).catch(() => {});
      await strapi.entityService.delete(ETUDIANT_ENTITY, student.id);
    }

    if (ownerProfile) {
      await strapi.db.query(PUBLICATION_ENTITY).deleteMany({ where: { owner: ownerProfile.id } }).catch(() => {});
      await strapi.db.query(LOGEMENT_ENTITY).deleteMany({ where: { owner: ownerProfile.id } }).catch(() => {});
      await strapi.entityService.delete(OWNER_ENTITY, ownerProfile.id);
    }

    return await strapi.entityService.delete(USER_ENTITY, targetUserId);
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

  async createLogement(data) {
    const payload = filterDataByAttributes(LOGEMENT_ENTITY, data || {});

    if (!payload.title || String(payload.title).trim() === "") {
      throw new Error("Le titre est obligatoire");
    }

    if (payload.price === undefined || payload.price === null || payload.price === "") {
      throw new Error("Le prix est obligatoire");
    }

    const parsedPrice = Number(payload.price);
    if (Number.isNaN(parsedPrice) || parsedPrice < 0) {
      throw new Error("Le prix doit être un nombre positif");
    }
    payload.price = parsedPrice;

    if (!payload.city || String(payload.city).trim() === "") {
      throw new Error("La ville est obligatoire");
    }

    if (!payload.location || String(payload.location).trim() === "") {
      payload.location = payload.city;
    }

    if (!payload.details || String(payload.details).trim() === "") {
      payload.details = "appartement";
    }

    payload.moderationStatus = payload.moderationStatus || "approved";

    const ownerIdFromPayload = Number(data?.owner || data?.ownerId || 0);
    const ownerUserId = Number(data?.ownerUserId || 0);

    if (ownerIdFromPayload > 0) {
      payload.owner = ownerIdFromPayload;
    } else if (ownerUserId > 0) {
      const ownerProfile = await strapi.db.query(OWNER_ENTITY).findOne({
        where: { user: ownerUserId },
      });
      if (!ownerProfile) {
        throw new Error("Owner introuvable pour ownerUserId fourni");
      }
      payload.owner = ownerProfile.id;
    }

    const created = await strapi.entityService.create(LOGEMENT_ENTITY, {
      data: payload,
    });

    await uploadLogementImagesFromBase64(created.id, data?.imagesBase64);

    return await strapi.db.query(LOGEMENT_ENTITY).findOne({
      where: { id: created.id },
      populate: {
        owner: { populate: ["user"] },
        images: true,
        reviews: true,
        reservations: true,
      },
    });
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
