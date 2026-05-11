"use strict";

const notificationService = require("../../notification/services/notification");
const { sendSmartStayEmail } = require("../../../utils/email");
const { deriveZoneFromGeo } = require("../../../utils/admin-zones");
const {
  getAdminScope,
  ensureAdminAccountIsActive,
  ensureZoneAllowed,
} = require("../../../utils/admin-rbac");

const POST_UID = "api::colocation-post.colocation-post";
const CHAT_UID = "api::roommate-chat.roommate-chat";
const MESSAGE_UID = "api::roommate-message.roommate-message";
const USER_UID = "plugin::users-permissions.user";
const STUDENT_UID = "api::etudiant.etudiant";
const NOTIFICATION_UID = "api::notification.notification";

const POST_POPULATE = {
  user: { fields: ["id", "username", "email"] },
  student: { fields: ["id", "nom", "prenom"] },
};

const CHAT_POPULATE = {
  users: { fields: ["id", "username", "email"] },
  colocationPost: { fields: ["id", "city", "budget", "logementType", "status"] },
  contactRequestedBy: { fields: ["id"] },
  blockedBy: { fields: ["id"] },
  blockedUser: { fields: ["id"] },
};

const MESSAGE_POPULATE = {
  sender: { fields: ["id", "username", "email"] },
  attachment: true,
};
const CONTACT_PENDING = "pending";
const CONTACT_ACCEPTED = "accepted";
const CONTACT_REJECTED = "rejected";
const MESSAGE_DELETE_WINDOW_MS = 10 * 60 * 1000;

const toNumber = (value) => {
  if (value === undefined || value === null || value === "") return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

const normalizeText = (value) => String(value || "").trim();
const normalizeOptionalText = (value) => {
  const text = normalizeText(value);
  return text ? text : null;
};
const inferAttachmentKind = (file = {}) => {
  const mime = String(file?.mimetype || file?.type || "").toLowerCase();
  if (mime.startsWith("audio/")) return "audio";
  if (mime.startsWith("image/")) return "image";
  return "file";
};

const parseNumber = (value, fallback) => {
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed >= 0 ? parsed : fallback;
};

const ensureRequired = (value, message) => {
  if (!normalizeText(value)) throw new Error(message);
};

const ensureStudentByUserId = async (userId) => {
  const student = await strapi.db.query(STUDENT_UID).findOne({
    where: { user: Number(userId) },
    populate: ["user"],
  });
  if (!student) throw new Error("Profil étudiant introuvable");
  return student;
};

const getUserById = async (userId) => {
  const user = await strapi.db.query(USER_UID).findOne({
    where: { id: Number(userId) },
    select: ["id", "username", "email"],
  });
  if (!user) throw new Error("Utilisateur introuvable");
  return user;
};

const getStudentProfileByUserId = async (userId) => {
  return await strapi.db.query(STUDENT_UID).findOne({
    where: { user: Number(userId) },
    populate: ["photo"],
  });
};

const getPostById = async (postId) => {
  const post = await strapi.db.query(POST_UID).findOne({
    where: { id: Number(postId) },
    populate: POST_POPULATE,
  });
  if (!post) throw new Error("Publication introuvable");
  return post;
};

const sanitizePostForPublic = (post, { includeEmail = false } = {}) => {
  const studentName =
    `${post?.student?.prenom || ""} ${post?.student?.nom || ""}`.trim() ||
    post?.name ||
    post?.user?.username ||
    "Étudiant";

  return {
    id: Number(post.id),
    userId: Number(post?.user?.id || post?.user || 0),
    name: studentName,
    ...(includeEmail ? { email: post?.email || post?.user?.email || null } : {}),
    wilaya: post.wilaya || "",
    city: post.city || "",
    budget: Number(post.budget || 0),
    logementType: post.logementType || "colocation",
    description: post.description || "",
    images: Array.isArray(post.images) ? post.images : [],
    preferences: {
      gender: post.preferenceGender || "mixed",
      smoker: !!post.preferenceSmoker,
      lifestyle: post.preferenceLifestyle || "calme",
    },
    status: post.status || "active",
    moderationAction: post.moderationAction || "create",
    ...(includeEmail
      ? {
          pendingUpdateData:
            post.pendingUpdateData && typeof post.pendingUpdateData === "object"
              ? post.pendingUpdateData
              : null,
          moderationReason: post.moderationReason || null,
        }
      : {}),
    createdAt: post.createdAt || null,
    updatedAt: post.updatedAt || null,
    badges: {
      available: post.status === "active",
      quickReply: true,
    },
  };
};

const getParticipantKey = (a, b) => {
  const sorted = [Number(a), Number(b)].sort((x, y) => x - y);
  return `${sorted[0]}:${sorted[1]}`;
};

const ensureChatMembership = async (chatId, userId) => {
  const chat = await strapi.db.query(CHAT_UID).findOne({
    where: { id: Number(chatId) },
    populate: CHAT_POPULATE,
  });
  if (!chat) throw new Error("Chat introuvable");
  const isMember = (chat.users || []).some((item) => Number(item.id) === Number(userId));
  if (!isMember) throw new Error("Accès refusé à ce chat");
  return chat;
};

const normalizeImagesBase64Payload = (payload = {}) => {
  const rawImages = Array.isArray(payload?.imagesBase64) ? payload.imagesBase64 : [];
  return rawImages
    .map((image) => {
      const imageBase64 = normalizeText(image?.imageBase64);
      if (!imageBase64) return null;
      return {
        fileName: normalizeText(image?.fileName) || "colocation.png",
        mimeType: normalizeText(image?.mimeType) || "image/png",
        imageBase64,
      };
    })
    .filter(Boolean)
    .slice(0, 8);
};

const listColocationReviewers = async ({ wilaya, city }) => {
  const normalizedWilaya = normalizeText(wilaya).toLowerCase();
  const zone = deriveZoneFromGeo({
    wilaya: normalizedWilaya || null,
    city: normalizeText(city),
  });

  const reviewers = await strapi.db.query(USER_UID).findMany({
    where: {
      blocked: false,
      admin_status: "active",
      $or: [
        { user_role: "super_admin" },
        { admin_role: "super_admin" },
        {
          $and: [
            { $or: [{ user_role: "admin" }, { admin_role: "admin" }] },
            ...(zone ? [{ admin_zone: zone }] : []),
          ],
        },
      ],
    },
    select: ["id"],
    limit: 500,
  });

  return reviewers
    .map((item) => Number(item?.id || 0))
    .filter((id) => id > 0);
};

const notifyColocationReviewers = async ({ post, user }) => {
  const reviewerIds = await listColocationReviewers({
    wilaya: post?.wilaya,
    city: post?.city,
  });
  if (!reviewerIds.length) {
    return;
  }

  const moderationAction = String(post?.moderationAction || "create").trim().toLowerCase();
  const title =
    moderationAction === "delete"
      ? "Suppression publication colocation"
      : moderationAction === "update"
      ? "Modification publication colocation"
      : "Nouvelle annonce colocation";
  const actionLabel =
    moderationAction === "delete"
      ? "demande la suppression d une publication"
      : moderationAction === "update"
      ? "a modifie une publication"
      : "a publie une annonce";
  const message = `${user?.username || "Étudiant"} ${actionLabel} en attente de validation (${post?.city || "zone inconnue"}).`;
  for (const reviewerId of reviewerIds) {
    await strapi.entityService.create(NOTIFICATION_UID, {
      data: {
        user: reviewerId,
        title,
        message,
        type: "system",
        priority: "high",
        dataRefId: Number(post.id),
        dataRefType: "colocation_post",
        isRead: false,
      },
    });
  }
};

const getPostZone = (post = {}) =>
  deriveZoneFromGeo({
    wilaya: post?.wilaya,
    city: post?.city,
  });

module.exports = {
  async createPost(userId, data = {}) {
    const user = await getUserById(userId);
    const student = await strapi.db.query(STUDENT_UID).findOne({
      where: { user: Number(userId) },
      populate: ["user"],
    });

    ensureRequired(data.city, "Ville obligatoire");
    ensureRequired(data.description, "Description obligatoire");
    const budget = toNumber(data.budget);
    if (budget === null || budget <= 0) throw new Error("Budget obligatoire");
    const images = normalizeImagesBase64Payload(data);

    const post = await strapi.entityService.create(POST_UID, {
      data: {
        user: user.id,
        ...(student ? { student: student.id } : {}),
        name: user.username || "Étudiant",
        email: user.email || "",
        wilaya: normalizeText(data.wilaya),
        city: normalizeText(data.city),
        budget,
        logementType: normalizeText(data.logementType) || "colocation",
        description: normalizeText(data.description),
        images,
        preferenceGender: normalizeText(data?.preferences?.gender) || "mixed",
        preferenceSmoker: !!data?.preferences?.smoker,
        preferenceLifestyle: normalizeText(data?.preferences?.lifestyle) || "calme",
        status: "pending",
        moderationAction: "create",
      },
      populate: POST_POPULATE,
    });

    await notifyColocationReviewers({ post, user });

    return sanitizePostForPublic(post);
  },

  async listPosts() {
    const posts = await strapi.db.query(POST_UID).findMany({
      where: { status: "active" },
      populate: POST_POPULATE,
      orderBy: { createdAt: "desc" },
    });

    return posts
      .filter((post) => String(post?.moderationAction || "create") !== "delete")
      .map((post) => sanitizePostForPublic(post));
  },

  async listPendingPosts(adminUser, query = {}) {
    const scope = getAdminScope(adminUser || {});
    ensureAdminAccountIsActive(scope);

    const limit = Math.min(parseNumber(query._limit, 25), 100);
    const start = parseNumber(query._start, 0);
    const requestedStatus = normalizeText(query.status).toLowerCase();
    const validStatuses = ["pending", "active", "rejected"];

    let where = {};
    if (!requestedStatus) {
      where = { status: { $in: validStatuses } };
    } else if (requestedStatus === "pending") {
      where = {
        $or: [
          { status: "pending" },
          {
            status: "active",
            moderationAction: { $in: ["update", "delete"] },
          },
        ],
      };
    } else if (validStatuses.includes(requestedStatus)) {
      where = { status: requestedStatus };
    } else {
      where = { status: { $in: validStatuses } };
    }

    const allPending = await strapi.db.query(POST_UID).findMany({
      where,
      populate: POST_POPULATE,
      orderBy: { createdAt: "desc" },
    });

    const filtered = allPending.filter((post) => {
      if (scope.isSuperAdmin) return true;
      const zone = getPostZone(post);
      if (!zone || !scope.zone) return false;
      return zone === scope.zone;
    });

    const pageItems = filtered.slice(start, start + limit);
    return {
      data: pageItems.map((post) => sanitizePostForPublic(post, { includeEmail: true })),
      meta: {
        pagination: {
          pageSize: limit,
          start,
          total: filtered.length,
        },
      },
    };
  },

  async validatePost(adminUser, postId, { approved, reason } = {}) {
    const scope = getAdminScope(adminUser || {});
    ensureAdminAccountIsActive(scope);

    const post = await getPostById(postId);
    const targetZone = getPostZone(post);
    ensureZoneAllowed(scope, targetZone);

    const normalizedReason = String(reason || "").trim();
    if (!approved && !normalizedReason) {
      throw new Error("Le motif de refus est obligatoire");
    }
    const moderationAction = String(post?.moderationAction || "create").trim().toLowerCase();

    if (approved && moderationAction === "delete") {
      const ownerUserId = Number(post?.user?.id || post?.user || 0);
      await strapi.entityService.delete(POST_UID, Number(postId));
      if (ownerUserId > 0) {
        await strapi.entityService.create(NOTIFICATION_UID, {
          data: {
            user: ownerUserId,
            title: "Suppression publication validée",
            message: "Votre demande de suppression de publication colocation a été validée.",
            type: "system",
            priority: "high",
            dataRefId: Number(postId),
            dataRefType: "colocation_post",
            isRead: false,
          },
        });
      }
      return {
        id: Number(postId),
        status: "deleted",
        moderationAction: "delete",
        deleted: true,
      };
    }

    const pendingUpdateData =
      post?.pendingUpdateData && typeof post.pendingUpdateData === "object"
        ? post.pendingUpdateData
        : {};
    const updated = await strapi.entityService.update(POST_UID, Number(postId), {
      data: approved
        ? {
            ...(moderationAction === "update" ? pendingUpdateData : {}),
            status: "active",
            moderationAction: "create",
            pendingUpdateData: null,
            moderationReason: null,
          }
        : {
            status:
              moderationAction === "update" || moderationAction === "delete"
                ? "active"
                : "rejected",
            moderationAction: "create",
            pendingUpdateData: null,
            moderationReason: normalizedReason,
          },
      populate: POST_POPULATE,
    });

    const ownerUserId = Number(updated?.user?.id || updated?.user || 0);
    const ownerEmail = String(updated?.user?.email || "").trim().toLowerCase();
    if (ownerUserId > 0) {
      const isDeleteAction = moderationAction === "delete";
      const isUpdateAction = moderationAction === "update";
      await strapi.entityService.create(NOTIFICATION_UID, {
        data: {
          user: ownerUserId,
          title: approved
            ? isDeleteAction
              ? "Suppression publication validée"
              : isUpdateAction
              ? "Modification publication validée"
              : "Annonce colocation validée"
            : isDeleteAction
            ? "Suppression publication refusée"
            : isUpdateAction
            ? "Modification publication refusée"
            : "Annonce colocation refusée",
          message: approved
            ? isDeleteAction
              ? "Votre demande de suppression de publication colocation a été validée."
              : isUpdateAction
              ? "Votre modification de publication colocation a été validée."
              : "Votre annonce colocation a été validée par l'administration."
            : `Votre demande colocation a été refusée. Raison: ${normalizedReason}`,
          type: "system",
          priority: "high",
          dataRefId: Number(updated.id),
          dataRefType: "colocation_post",
          isRead: false,
        },
      });
    }

    if (ownerEmail) {
      const isDeleteAction = moderationAction === "delete";
      const isUpdateAction = moderationAction === "update";
      try {
        await sendSmartStayEmail({
          to: ownerEmail,
          subject: approved
            ? "Publication colocation acceptée - SmartStay"
            : "Publication colocation refusée - SmartStay",
          preheader: approved
            ? "Votre publication colocation est validée"
            : "Votre publication colocation est refusée",
          badge: "Modération colocation",
          title: approved ? "Publication acceptée" : "Publication refusée",
          greeting: `Bonjour ${updated?.user?.username || "étudiant"},`,
          intro: approved
            ? isDeleteAction
              ? "Votre demande de suppression de publication colocation a été acceptée."
              : isUpdateAction
              ? "Votre demande de modification de publication colocation a été acceptée."
              : "Votre publication colocation a été acceptée."
            : "Votre demande de publication colocation a été refusée.",
          highlights: approved
            ? [`Ville: ${updated?.city || "Non définie"}`]
            : [
                `Ville: ${updated?.city || "Non définie"}`,
                `Motif: ${normalizedReason}`,
              ],
          note: approved
            ? "La publication est maintenant active sur SmartStay."
            : "Vous pouvez corriger les informations puis renvoyer la demande.",
          footer: "SmartStay • Validation des colocations",
        });
      } catch (emailError) {
        strapi.log.error("Erreur email validation publication étudiant", emailError);
      }
    }

    return sanitizePostForPublic(updated, { includeEmail: true });
  },

  async getPost(currentUserId, postId) {
    await getUserById(currentUserId);
    const post = await getPostById(postId);
    return sanitizePostForPublic(post, {
      includeEmail: Number(post?.user?.id || 0) === Number(currentUserId),
    });
  },

  async updatePost(currentUserId, postId, data = {}) {
    const post = await getPostById(postId);
    if (Number(post?.user?.id || post?.user || 0) !== Number(currentUserId)) {
      throw new Error("Seul le propriétaire peut modifier cette publication");
    }
    const user = await getUserById(currentUserId);

    const updateData = {};
    if (data.wilaya !== undefined) {
      updateData.wilaya = normalizeText(data.wilaya);
    }
    if (data.city !== undefined) {
      ensureRequired(data.city, "Ville obligatoire");
      updateData.city = normalizeText(data.city);
    }
    if (data.budget !== undefined) {
      const budget = toNumber(data.budget);
      if (budget === null || budget <= 0) throw new Error("Budget obligatoire");
      updateData.budget = budget;
    }
    if (data.logementType !== undefined) {
      updateData.logementType = normalizeText(data.logementType) || "colocation";
    }
    if (data.description !== undefined) {
      ensureRequired(data.description, "Description obligatoire");
      updateData.description = normalizeText(data.description);
    }
    if (data.imagesBase64 !== undefined) {
      updateData.images = normalizeImagesBase64Payload(data);
    }
    if (data.preferences !== undefined && typeof data.preferences === "object") {
      if (data.preferences.gender !== undefined) {
        updateData.preferenceGender = normalizeText(data.preferences.gender) || "mixed";
      }
      if (data.preferences.smoker !== undefined) {
        updateData.preferenceSmoker = !!data.preferences.smoker;
      }
      if (data.preferences.lifestyle !== undefined) {
        updateData.preferenceLifestyle =
          normalizeText(data.preferences.lifestyle) || "calme";
      }
    }

    const currentStatus = String(post?.status || "").trim().toLowerCase();
    const currentAction = String(post?.moderationAction || "create").trim().toLowerCase();
    const isAlreadyActive = currentStatus === "active";
    const isPendingDelete = currentAction === "delete";
    if (isPendingDelete) {
      throw new Error("Une demande de suppression est déjà en attente");
    }

    const moderationData = isAlreadyActive
      ? {
          moderationAction: "update",
          pendingUpdateData: updateData,
          moderationReason: null,
        }
      : {
          ...updateData,
          status: "pending",
          moderationAction: "create",
          pendingUpdateData: null,
          moderationReason: null,
        };

    const updated = await strapi.entityService.update(POST_UID, Number(postId), {
      data: moderationData,
      populate: POST_POPULATE,
    });
    await notifyColocationReviewers({ post: updated, user });
    return sanitizePostForPublic(updated, { includeEmail: true });
  },

  async deletePost(currentUserId, postId) {
    const post = await getPostById(postId);
    if (Number(post?.user?.id || post?.user || 0) !== Number(currentUserId)) {
      throw new Error("Seul le propriétaire peut supprimer cette publication");
    }
    const user = await getUserById(currentUserId);
    const currentAction = String(post?.moderationAction || "create").trim().toLowerCase();
    if (currentAction === "delete") {
      throw new Error("Une demande de suppression est déjà en attente");
    }
    const isAlreadyActive = String(post?.status || "").trim().toLowerCase() === "active";
    const updated = await strapi.entityService.update(POST_UID, Number(postId), {
      data: {
        status: isAlreadyActive ? "active" : "pending",
        moderationAction: "delete",
        pendingUpdateData: null,
        moderationReason: null,
      },
      populate: POST_POPULATE,
    });
    await notifyColocationReviewers({ post: updated, user });
    return sanitizePostForPublic(updated, { includeEmail: true });
  },

  async adminUpdatePost(adminUser, postId, data = {}) {
    const scope = getAdminScope(adminUser || {});
    ensureAdminAccountIsActive(scope);

    const post = await getPostById(postId);
    const currentZone = getPostZone(post);
    ensureZoneAllowed(scope, currentZone);

    const updateData = {};
    if (data.wilaya !== undefined) {
      updateData.wilaya = normalizeText(data.wilaya);
    }
    if (data.city !== undefined) {
      ensureRequired(data.city, "Ville obligatoire");
      updateData.city = normalizeText(data.city);
    }
    if (data.budget !== undefined) {
      const budget = toNumber(data.budget);
      if (budget === null || budget <= 0) throw new Error("Budget obligatoire");
      updateData.budget = budget;
    }
    if (data.logementType !== undefined) {
      updateData.logementType = normalizeText(data.logementType) || "colocation";
    }
    if (data.description !== undefined) {
      ensureRequired(data.description, "Description obligatoire");
      updateData.description = normalizeText(data.description);
    }
    if (data.preferences !== undefined && typeof data.preferences === "object") {
      if (data.preferences.gender !== undefined) {
        updateData.preferenceGender = normalizeText(data.preferences.gender) || "mixed";
      }
      if (data.preferences.smoker !== undefined) {
        updateData.preferenceSmoker = !!data.preferences.smoker;
      }
      if (data.preferences.lifestyle !== undefined) {
        updateData.preferenceLifestyle =
          normalizeText(data.preferences.lifestyle) || "calme";
      }
    }

    if (Object.keys(updateData).length === 0) {
      throw new Error("Aucune donnée valide fournie pour la modification");
    }

    const targetZone = getPostZone({
      ...post,
      ...updateData,
    });
    ensureZoneAllowed(scope, targetZone);

    const updated = await strapi.entityService.update(POST_UID, Number(postId), {
      data: {
        ...updateData,
        moderationAction: "create",
        pendingUpdateData: null,
        moderationReason: null,
      },
      populate: POST_POPULATE,
    });

    const ownerUserId = Number(updated?.user?.id || updated?.user || 0);
    if (ownerUserId > 0) {
      await strapi.entityService.create(NOTIFICATION_UID, {
        data: {
          user: ownerUserId,
          title: "Publication colocation modifiée",
          message: "Votre publication colocation a été modifiée par l'administration.",
          type: "system",
          priority: "high",
          dataRefId: Number(updated.id),
          dataRefType: "colocation_post",
          isRead: false,
        },
      });
    }

    return sanitizePostForPublic(updated, { includeEmail: true });
  },

  async adminDeletePost(adminUser, postId, { reason } = {}) {
    const scope = getAdminScope(adminUser || {});
    ensureAdminAccountIsActive(scope);

    const normalizedReason = normalizeText(reason);
    if (!normalizedReason) {
      throw new Error("Le motif de suppression est obligatoire");
    }

    const post = await getPostById(postId);
    const postZone = getPostZone(post);
    ensureZoneAllowed(scope, postZone);

    const ownerUserId = Number(post?.user?.id || post?.user || 0);
    await strapi.entityService.delete(POST_UID, Number(postId));

    if (ownerUserId > 0) {
      await strapi.entityService.create(NOTIFICATION_UID, {
        data: {
          user: ownerUserId,
          title: "Publication colocation supprimée",
          message: `Votre publication colocation a été supprimée par l'administration. Motif: ${normalizedReason}`,
          type: "system",
          priority: "high",
          dataRefId: Number(postId),
          dataRefType: "colocation_post",
          isRead: false,
        },
      });
    }

    return {
      id: Number(postId),
      deleted: true,
      reason: normalizedReason,
    };
  },

  async listMyPosts(currentUserId) {
    await ensureStudentByUserId(currentUserId);
    const posts = await strapi.db.query(POST_UID).findMany({
      where: { user: Number(currentUserId) },
      populate: POST_POPULATE,
      orderBy: { createdAt: "desc" },
    });
    return posts.map((post) => sanitizePostForPublic(post, { includeEmail: true }));
  },

  async contactPost(currentUserId, postId) {
    await ensureStudentByUserId(currentUserId);
    const post = await getPostById(postId);
    const targetUserId = Number(post?.user?.id || post?.user || 0);
    if (!targetUserId) throw new Error("Auteur de la publication introuvable");
    if (Number(targetUserId) === Number(currentUserId)) {
      throw new Error("Impossible de contacter votre propre publication");
    }

    const participantKey = getParticipantKey(currentUserId, targetUserId);
    let chat = await strapi.db.query(CHAT_UID).findOne({
      where: {
        participantKey,
        colocationPost: Number(postId),
      },
      populate: CHAT_POPULATE,
    });

    if (!chat) {
      const requestMessage = "Salut 👋 je suis intéressé par ta colocation";
      chat = await strapi.entityService.create(CHAT_UID, {
        data: {
          participantKey,
          users: { connect: [{ id: Number(currentUserId) }, { id: targetUserId }] },
          colocationPost: Number(postId),
          lastMessage: requestMessage,
          lastMessageAt: new Date().toISOString(),
          contactStatus: CONTACT_PENDING,
          contactRequestedBy: Number(currentUserId),
          contactRequestMessage: requestMessage,
        },
        populate: CHAT_POPULATE,
      });

      await strapi.entityService.create(MESSAGE_UID, {
        data: {
          chat: Number(chat.id),
          sender: Number(currentUserId),
          text: requestMessage,
          isRead: false,
        },
      });

      await notificationService.createNotification({
        userId: targetUserId,
        title: "Nouvelle demande colocation",
        message: "Un étudiant vous a contacté pour votre annonce colocation.",
        type: "colocation_request",
        priority: "medium",
        dataRefId: Number(chat.id),
        dataRefType: "roommate_chat",
      });
    }

    return {
      chat: {
        id: Number(chat.id),
        postId: Number(postId),
        users: (chat.users || []).map((u) => ({
          id: Number(u.id),
          username: u.username || "",
        })),
        lastMessage: chat.lastMessage || "",
        lastMessageAt: chat.lastMessageAt || null,
        contactStatus: chat.contactStatus || CONTACT_PENDING,
        requestedByUserId: Number(
          chat?.contactRequestedBy?.id || chat?.contactRequestedBy || 0
        ),
      },
    };
  },

  async contactUser(currentUserId, targetUserId) {
    await ensureStudentByUserId(currentUserId);
    const safeTargetUserId = Number(targetUserId);
    if (!safeTargetUserId) throw new Error("Utilisateur cible introuvable");
    if (safeTargetUserId === Number(currentUserId)) {
      throw new Error("Impossible de contacter votre propre profil");
    }

    await getUserById(safeTargetUserId);

    const participantKey = getParticipantKey(currentUserId, safeTargetUserId);
    const existingChats = await strapi.db.query(CHAT_UID).findMany({
      where: { participantKey },
      populate: CHAT_POPULATE,
      orderBy: { updatedAt: "desc" },
      limit: 1,
    });
    const existing = Array.isArray(existingChats) ? existingChats[0] : null;
    if (existing?.id) {
      return {
        chat: {
          id: Number(existing.id),
          postId: Number(existing?.colocationPost?.id || existing?.colocationPost || 0),
          participantKey: existing.participantKey,
          contactStatus: existing.contactStatus || CONTACT_PENDING,
        },
      };
    }

    const latestTargetPost = await strapi.db.query(POST_UID).findOne({
      where: {
        user: safeTargetUserId,
        status: "active",
      },
      orderBy: { createdAt: "desc" },
      populate: POST_POPULATE,
    });

    if (!latestTargetPost?.id) {
      throw new Error("Aucune publication colocation active pour cet utilisateur");
    }

    return await this.contactPost(currentUserId, Number(latestTargetPost.id));
  },

  async listMyChats(currentUserId) {
    await ensureStudentByUserId(currentUserId);
    const chats = await strapi.db.query(CHAT_UID).findMany({
      where: { users: { id: Number(currentUserId) } },
      populate: CHAT_POPULATE,
      orderBy: { lastMessageAt: "desc" },
    });

    return await Promise.all(chats.map(async (chat) => {
      const peer = (chat.users || []).find(
        (u) => Number(u.id) !== Number(currentUserId)
      );
      const peerProfile = peer?.id ? await getStudentProfileByUserId(peer.id) : null;
      const requestedByUserId = Number(
        chat?.contactRequestedBy?.id || chat?.contactRequestedBy || 0
      );
      const unreadCountData = await this.unreadCount(currentUserId, chat.id);
      return {
        id: Number(chat.id),
        postId: Number(chat?.colocationPost?.id || chat?.colocationPost || 0),
        peer: peer
          ? { id: Number(peer.id), username: peer.username || "Étudiant" }
          : null,
        peerProfileId: Number(peerProfile?.id || 0),
        peerAvatarUrl: peerProfile?.photo?.url || null,
        lastMessage: chat.lastMessage || "",
        lastMessageAt: chat.lastMessageAt || null,
        contactStatus: chat.contactStatus || CONTACT_ACCEPTED,
        requestedByUserId,
        unreadCount: Number(unreadCountData?.unreadCount || 0),
        isBlocked:
          Number(chat?.blockedBy?.id || chat?.blockedBy || 0) > 0 &&
          Number(chat?.blockedUser?.id || chat?.blockedUser || 0) > 0,
        blockedByUserId: Number(chat?.blockedBy?.id || chat?.blockedBy || 0) || null,
        blockedUserId: Number(chat?.blockedUser?.id || chat?.blockedUser || 0) || null,
        blockedAt: chat?.blockedAt || null,
      };
    }));
  },

  async getChatMessages(currentUserId, chatId) {
    await ensureStudentByUserId(currentUserId);
    await ensureChatMembership(chatId, currentUserId);

    const messages = await strapi.db.query(MESSAGE_UID).findMany({
      where: { chat: Number(chatId) },
      populate: MESSAGE_POPULATE,
      orderBy: { createdAt: "asc" },
    });

    return messages.map((msg) => ({
      id: Number(msg.id),
      chatId: Number(chatId),
      senderId: Number(msg?.sender?.id || msg?.sender || 0),
      senderName: msg?.sender?.username || "Utilisateur",
      text: msg.text || "",
      attachmentUrl: normalizeOptionalText(msg?.attachment?.url),
      attachmentMimeType: normalizeOptionalText(msg?.attachment?.mime),
      createdAt: msg.createdAt || null,
      isRead: !!msg.isRead,
      isMine: Number(msg?.sender?.id || msg?.sender || 0) === Number(currentUserId),
    }));
  },

  async sendChatMessage(currentUserId, chatId, data = {}, files = null) {
    await ensureStudentByUserId(currentUserId);
    const chat = await ensureChatMembership(chatId, currentUserId);
    if ((chat.contactStatus || CONTACT_ACCEPTED) !== CONTACT_ACCEPTED) {
      throw new Error("La demande de contact doit être acceptée avant de discuter");
    }
    const blockedByUserId = Number(chat?.blockedBy?.id || chat?.blockedBy || 0);
    const blockedUserId = Number(chat?.blockedUser?.id || chat?.blockedUser || 0);
    if (blockedByUserId > 0 && blockedUserId > 0) {
      throw new Error("Vous ne pouvez pas envoyer de message dans ce chat");
    }

    const text = normalizeOptionalText(data.text);
    const fileInput =
      files?.attachment ||
      files?.file ||
      files?.["files.attachment"] ||
      files?.["files.file"] ||
      files?.files?.attachment ||
      files?.files?.file ||
      null;
    const firstFile = Array.isArray(fileInput) ? fileInput[0] : fileInput;
    if (!text && !firstFile) throw new Error("Message obligatoire");

    const message = await strapi.entityService.create(MESSAGE_UID, {
      data: {
        chat: Number(chatId),
        sender: Number(currentUserId),
        text,
        isRead: false,
      },
      populate: MESSAGE_POPULATE,
    });

    if (firstFile) {
      await strapi.plugin("upload").service("upload").upload({
        data: {
          refId: Number(message.id),
          ref: MESSAGE_UID,
          field: "attachment",
        },
        files: [firstFile],
      });
    }

    const freshMessage = await strapi.db.query(MESSAGE_UID).findOne({
      where: { id: Number(message.id) },
      populate: MESSAGE_POPULATE,
    });

    const attachmentKind = firstFile ? inferAttachmentKind(firstFile) : null;
    await strapi.entityService.update(CHAT_UID, Number(chatId), {
      data: {
        lastMessage: firstFile
          ? attachmentKind === "audio"
            ? "Vocal"
            : "Photo"
          : (text || "Message"),
        lastMessageAt: new Date().toISOString(),
      },
    });

    const recipient = (chat.users || []).find(
      (item) => Number(item.id) !== Number(currentUserId)
    );
    const recipientId = Number(recipient?.id || 0);
    if (recipientId > 0) {
      await notificationService.createNotification({
        userId: recipientId,
        title: "Nouveau message",
        message: "Vous avez reçu un nouveau message colocation.",
        type: "message",
        priority: "medium",
        dataRefId: Number(chatId),
        dataRefType: "roommate_chat",
      });
    }

    return {
      id: Number(freshMessage.id),
      chatId: Number(chatId),
      senderId: Number(freshMessage?.sender?.id || currentUserId),
      senderName: freshMessage?.sender?.username || "Utilisateur",
      text: freshMessage.text || "",
      attachmentUrl: normalizeOptionalText(freshMessage?.attachment?.url),
      attachmentMimeType: normalizeOptionalText(freshMessage?.attachment?.mime),
      createdAt: freshMessage.createdAt || null,
      isRead: !!freshMessage.isRead,
      isMine: true,
    };
  },

  async acceptChatRequest(currentUserId, chatId, data = {}) {
    await ensureStudentByUserId(currentUserId);
    const chat = await ensureChatMembership(chatId, currentUserId);
    const requestedByUserId = Number(
      chat?.contactRequestedBy?.id || chat?.contactRequestedBy || 0
    );
    if ((chat.contactStatus || CONTACT_PENDING) !== CONTACT_PENDING) {
      throw new Error("Cette demande a déjà été traitée");
    }
    if (requestedByUserId === Number(currentUserId)) {
      throw new Error("Seul le destinataire peut accepter cette demande");
    }

    await strapi.entityService.update(CHAT_UID, Number(chatId), {
      data: {
        contactStatus: CONTACT_ACCEPTED,
        contactResponseMessage: normalizeText(data?.message) || null,
        contactRespondedAt: new Date().toISOString(),
        lastMessage: "Demande de contact acceptée",
        lastMessageAt: new Date().toISOString(),
      },
    });
    return { id: Number(chatId), contactStatus: CONTACT_ACCEPTED };
  },

  async rejectChatRequest(currentUserId, chatId, data = {}) {
    await ensureStudentByUserId(currentUserId);
    const chat = await ensureChatMembership(chatId, currentUserId);
    const requestedByUserId = Number(
      chat?.contactRequestedBy?.id || chat?.contactRequestedBy || 0
    );
    if ((chat.contactStatus || CONTACT_PENDING) !== CONTACT_PENDING) {
      throw new Error("Cette demande a déjà été traitée");
    }
    if (requestedByUserId === Number(currentUserId)) {
      throw new Error("Seul le destinataire peut refuser cette demande");
    }

    await strapi.entityService.update(CHAT_UID, Number(chatId), {
      data: {
        contactStatus: CONTACT_REJECTED,
        contactResponseMessage: normalizeText(data?.message) || null,
        contactRespondedAt: new Date().toISOString(),
        lastMessage: "Demande de contact refusée",
        lastMessageAt: new Date().toISOString(),
      },
    });
    return { id: Number(chatId), contactStatus: CONTACT_REJECTED };
  },

  async markAllMessagesRead(currentUserId, chatId) {
    await ensureStudentByUserId(currentUserId);
    await ensureChatMembership(chatId, currentUserId);
    const messages = await strapi.db.query(MESSAGE_UID).findMany({
      where: { chat: Number(chatId), isRead: false },
      populate: MESSAGE_POPULATE,
    });

    const targetIds = messages
      .filter((item) => Number(item?.sender?.id || item?.sender || 0) !== Number(currentUserId))
      .map((item) => Number(item.id));

    for (const id of targetIds) {
      await strapi.db.query(MESSAGE_UID).update({
        where: { id },
        data: { isRead: true },
      });
    }

    return { updatedCount: targetIds.length };
  },

  async unreadCount(currentUserId, chatId) {
    await ensureStudentByUserId(currentUserId);
    await ensureChatMembership(chatId, currentUserId);
    const messages = await strapi.db.query(MESSAGE_UID).findMany({
      where: { chat: Number(chatId), isRead: false },
      populate: MESSAGE_POPULATE,
    });
    const unreadCount = messages.filter(
      (item) => Number(item?.sender?.id || item?.sender || 0) !== Number(currentUserId)
    ).length;
    return { unreadCount };
  },

  async blockChat(currentUserId, chatId) {
    await ensureStudentByUserId(currentUserId);
    const chat = await ensureChatMembership(chatId, currentUserId);
    const target = (chat.users || []).find((u) => Number(u.id) !== Number(currentUserId));
    const targetUserId = Number(target?.id || 0);
    if (!targetUserId) {
      throw new Error("Impossible de déterminer l'utilisateur à bloquer");
    }

    await strapi.entityService.update(CHAT_UID, Number(chatId), {
      data: {
        blockedBy: Number(currentUserId),
        blockedUser: targetUserId,
        blockedAt: new Date().toISOString(),
      },
    });

    return { id: Number(chatId), blockedByUserId: Number(currentUserId), blockedUserId: targetUserId };
  },

  async unblockChat(currentUserId, chatId) {
    await ensureStudentByUserId(currentUserId);
    const chat = await ensureChatMembership(chatId, currentUserId);
    const blockedByUserId = Number(chat?.blockedBy?.id || chat?.blockedBy || 0);
    if (!blockedByUserId) {
      return { id: Number(chatId), unblocked: true };
    }
    if (blockedByUserId !== Number(currentUserId)) {
      throw new Error("Seul l'utilisateur qui a bloqué peut débloquer");
    }

    await strapi.entityService.update(CHAT_UID, Number(chatId), {
      data: {
        blockedBy: null,
        blockedUser: null,
        blockedAt: null,
      },
    });

    return { id: Number(chatId), unblocked: true };
  },

  async deleteChatMessage(currentUserId, chatId, messageId) {
    await ensureStudentByUserId(currentUserId);
    await ensureChatMembership(chatId, currentUserId);
    const message = await strapi.db.query(MESSAGE_UID).findOne({
      where: {
        id: Number(messageId),
        chat: Number(chatId),
      },
      populate: MESSAGE_POPULATE,
    });
    if (!message) throw new Error("Message introuvable");

    const senderId = Number(message?.sender?.id || message?.sender || 0);
    if (senderId !== Number(currentUserId)) {
      throw new Error("Vous ne pouvez supprimer que vos propres messages");
    }
    const createdAt = Date.parse(message?.createdAt || "");
    if (Number.isFinite(createdAt) && Date.now() - createdAt > MESSAGE_DELETE_WINDOW_MS) {
      throw new Error("Vous pouvez supprimer un message pour tous uniquement dans les 10 minutes");
    }

    await strapi.entityService.delete(MESSAGE_UID, Number(messageId));
    return { deleted: true, id: Number(messageId), chatId: Number(chatId) };
  },
};
