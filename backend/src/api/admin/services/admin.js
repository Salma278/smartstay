"use strict";
const fs = require("fs/promises");
const path = require("path");
const crypto = require("crypto");
const { ForbiddenError } = require("@strapi/utils").errors;
const { sendSmartStayEmail } = require("../../../utils/email");
const paymentService = require("../../payment/services/payment");
const {
  getAdminScope,
  ensureAdminAccountIsActive,
  ensureSuperAdmin,
  ensureZoneAllowed,
} = require("../../../utils/admin-rbac");
const { deriveZoneFromGeo, normalizeZone, WILAYAS_BY_ZONE } = require("../../../utils/admin-zones");
const {
  validatePasswordOrThrow,
} = require("../../../utils/password-policy");

const USER_ENTITY = "plugin::users-permissions.user";
const ETUDIANT_ENTITY = "api::etudiant.etudiant";
const OWNER_ENTITY = "api::owner.owner";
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
const LOGEMENT_UPDATE_ENTITY = "api::logement-update.logement-update";
const COLOCATION_POST_ENTITY = "api::colocation-post.colocation-post";
const PAYMENT_ENTITY = "api::payment.payment";
const AGENT_IA_MESSAGE_ENTITY = "api::agent-ia-message.agent-ia-message";
const ROOMMATE_CHAT_ENTITY = "api::roommate-chat.roommate-chat";
const ROOMMATE_MESSAGE_ENTITY = "api::roommate-message.roommate-message";

const parseBoolean = (value) => {
  if (typeof value === "boolean") return value;
  if (typeof value === "string") return ["true", "1", "yes"].includes(value.toLowerCase());
  return undefined;
};

const getScopeOrThrow = (actorUser) => {
  const scope = getAdminScope(actorUser || {});
  ensureAdminAccountIsActive(scope);
  return scope;
};

const withZoneConstraint = (scope, where = {}) => {
  if (!scope || scope.isSuperAdmin) return where;
  if (!scope.zone) return { ...where, zone: "__no_zone__" };
  const fallbackWilayas = WILAYAS_BY_ZONE[scope.zone] || [];
  const zoneCondition = {
    $or: [
      { zone: scope.zone },
      { zone: { $null: true }, wilaya: { $in: fallbackWilayas } },
      { zone: { $null: true }, city: { $in: fallbackWilayas } },
    ],
  };

  if (!where || Object.keys(where).length === 0) return zoneCondition;
  return { $and: [where, zoneCondition] };
};

const computeZoneAndWilaya = (data = {}, fallback = {}) => {
  const wilaya =
    String(data?.wilaya || fallback?.wilaya || "")
      .trim()
      .toLowerCase() || null;
  const zone =
    normalizeZone(data?.zone) ||
    deriveZoneFromGeo({
      wilaya: data?.wilaya ?? fallback?.wilaya,
      city: data?.city ?? fallback?.city,
      location: data?.location ?? fallback?.location,
    }) ||
    normalizeZone(fallback?.zone);

  return { wilaya, zone };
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

const normalizeUserRole = (value) => String(value || "").trim().toLowerCase();

const isAdminLikeRole = (role) => {
  const normalized = normalizeUserRole(role);
  return normalized === "admin" || normalized === "super_admin";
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

const ACTIVITY_ACTIONS = [
  "USER_CREATE",
  "LOGEMENT_CREATE",
  "LOGEMENT_DELETE",
  "LOGEMENT_APPROVE",
  "LOGEMENT_REJECT",
  "USER_BLOCK",
  "ADMIN_ACTIVATE",
  "ADMIN_DEACTIVATE",
  "PUBLICATION_APPROVE",
  "PUBLICATION_REJECT",
  "COLOCATION_PUBLICATION_APPROVE",
  "COLOCATION_PUBLICATION_REJECT",
  "PAYMENT_PENDING",
  "PAYMENT_SUCCEEDED",
  "PAYMENT_REJECTED",
  "PAYMENT_FAILED",
  "PAYMENT_CANCELLED",
];

const normalizeActionReason = (reason) => {
  const normalized = String(reason || "").trim();
  if (!normalized) {
    throw new Error("Le motif est obligatoire");
  }
  if (normalized.length < 6) {
    throw new Error("Le motif doit contenir au moins 6 caractères");
  }
  return normalized;
};

const normalizeActivityAction = (action) => {
  const normalized = String(action || "").trim().toUpperCase();
  if (normalized === "PUBLICATION_APPROVE") return "LOGEMENT_APPROVE";
  if (normalized === "PUBLICATION_REJECT") return "LOGEMENT_REJECT";
  if (normalized === "COLOCATION_PUBLICATION_APPROVE") return "LOGEMENT_APPROVE";
  if (normalized === "COLOCATION_PUBLICATION_REJECT") return "LOGEMENT_REJECT";
  return normalized;
};

const getActivityLabel = (action) => {
  switch (normalizeActivityAction(action)) {
    case "USER_CREATE":
      return "Nouvel utilisateur";
    case "LOGEMENT_CREATE":
      return "Logement ajouté";
    case "LOGEMENT_DELETE":
      return "Logement supprimé";
    case "LOGEMENT_APPROVE":
      return "Logement approuvé";
    case "LOGEMENT_REJECT":
      return "Logement rejeté";
    case "USER_BLOCK":
      return "Utilisateur bloqué";
    case "ADMIN_ACTIVATE":
      return "Admin activé";
    case "ADMIN_DEACTIVATE":
      return "Admin désactivé";
    case "PAYMENT_PENDING":
      return "Paiement en attente";
    case "PAYMENT_SUCCEEDED":
      return "Paiement confirmé";
    case "PAYMENT_REJECTED":
      return "Paiement refusé";
    case "PAYMENT_FAILED":
      return "Paiement échoué";
    case "PAYMENT_CANCELLED":
      return "Paiement annulé";
    default:
      return "Activité administrateur";
  }
};

const getPaymentActivityType = (status) => {
  switch (String(status || "").trim().toLowerCase()) {
    case "succeeded":
      return "PAYMENT_SUCCEEDED";
    case "rejected":
      return "PAYMENT_REJECTED";
    case "failed":
      return "PAYMENT_FAILED";
    case "cancelled":
      return "PAYMENT_CANCELLED";
    case "pending":
      return "PAYMENT_PENDING";
    default:
      return null;
  }
};

const isPaymentInDashboardScope = (payment, scope) => {
  if (!scope || scope.isSuperAdmin) return true;
  if (!scope.zone) return false;

  const logement = payment?.logement || {};
  const logementZone = normalizeZone(logement.zone);
  if (logementZone) return logementZone === scope.zone;

  const fallbackWilayas = (WILAYAS_BY_ZONE[scope.zone] || []).map((item) =>
    String(item || "").trim().toLowerCase()
  );
  const wilaya = String(logement.wilaya || "").trim().toLowerCase();
  const city = String(logement.city || "").trim().toLowerCase();

  return fallbackWilayas.includes(wilaya) || fallbackWilayas.includes(city);
};

const getPaymentOwnerName = (payment) => {
  const owner = payment?.owner || payment?.logement?.owner || {};
  const user = owner?.user || {};
  return owner?.agencyName || user?.username || user?.email || null;
};

const mapPaymentToActivity = (payment) => {
  const type = getPaymentActivityType(payment?.status);
  if (!type) return null;

  const targetName = payment?.logement?.title || "Logement";
  const ownerName = getPaymentOwnerName(payment);
  const amount = payment?.amount !== undefined && payment?.amount !== null ? Number(payment.amount) : null;
  const currency = String(payment?.currency || "tnd").toUpperCase();
  const amountLabel = amount !== null && Number.isFinite(amount) ? `${amount.toFixed(2)} ${currency}` : null;
  const labelDetails = [targetName, ownerName, amountLabel].filter(Boolean).join(" - ");
  const createdAt = payment?.updatedAt || payment?.paidAt || payment?.createdAt;

  return {
    type,
    label: labelDetails ? `${getActivityLabel(type)} - ${labelDetails}` : getActivityLabel(type),
    date: createdAt,
    targetType: "payment",
    targetName,
    ownerName,
    amount,
    currency: payment?.currency || "tnd",
    status: payment?.status || null,
    reason: payment?.rejectionReason || null,
    createdAt,
  };
};

const ADMIN_MESSAGE_POPULATE = {
  sender: true,
  attachment: true,
  repliedTo: {
    populate: {
      sender: true,
      attachment: true,
    },
  },
};

const formatAttachment = (attachment) => {
  if (!attachment) return null;
  return {
    id: attachment.id || null,
    name: attachment.name || attachment.hash || "piece_jointe",
    url: attachment.url || null,
    mime: attachment.mime || attachment.type || null,
    size: attachment.size || null,
    ext: attachment.ext || null,
  };
};

const parseLocationFromText = (text = "") => {
  const value = String(text || "");
  const match =
    value.match(/[?&]q=(-?\d+(?:\.\d+)?),\s*(-?\d+(?:\.\d+)?)/i) ||
    value.match(/@(-?\d+(?:\.\d+)?),\s*(-?\d+(?:\.\d+)?)/i) ||
    value.match(/\b(-?\d{1,2}(?:\.\d+)?),\s*(-?\d{1,3}(?:\.\d+)?)\b/);
  if (!match) return null;
  const lat = Number(match[1]);
  const lng = Number(match[2]);
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return null;
  return { lat, lng };
};

const isLocationText = (text = "") => {
  const value = String(text || "").trim().toLowerCase();
  return (
    value.includes("maps.google.") ||
    value.includes("google.com/maps") ||
    value.includes("maps.app.goo.gl") ||
    parseLocationFromText(value) !== null
  );
};

const messageTypeLabel = (message) => {
  const type = String(message?.messageType || "").trim().toLowerCase();
  const attachment = message?.attachment || null;
  const mime = String(attachment?.mime || attachment?.type || "").trim().toLowerCase();
  if (type === "image" || mime.startsWith("image/")) return "Image";
  if (type === "audio" || mime.startsWith("audio/")) return "Audio";
  if (type === "file" || attachment) return "Fichier";
  if (type === "location" || isLocationText(message?.text)) return "Localisation";
  return "Message";
};

const buildMessagePreview = (message) => {
  const text = String(message?.text || "").trim();
  const label = messageTypeLabel(message);
  const attachmentName = message?.attachment?.name || message?.attachment?.hash || "";

  if (label === "Message") return text || "Message";
  if (label === "Localisation") {
    return text || message?.locationLabel || "Localisation partagée";
  }
  if (text) return `${label}: ${text}`;
  if (attachmentName) return `${label}: ${attachmentName}`;
  return label;
};

const formatAdminMessage = (message) => {
  const parsedLocation = parseLocationFromText(message?.text);
  const label = messageTypeLabel(message);
  return {
    id: message?.id || null,
    text: message?.text || null,
    messageType:
      label === "Localisation" ? "location" : message?.messageType || "text",
    preview: buildMessagePreview(message),
    sender: message?.sender || null,
    attachment: formatAttachment(message?.attachment),
    locationLat: message?.locationLat ?? parsedLocation?.lat ?? null,
    locationLng: message?.locationLng ?? parsedLocation?.lng ?? null,
    locationLabel:
      message?.locationLabel ||
      (label === "Localisation" ? message?.text || "Localisation partagée" : null),
    isRead: message?.isRead === true,
    createdAt: message?.createdAt || null,
    updatedAt: message?.updatedAt || null,
  };
};

const AGENT_IA_PARTICIPANT = {
  id: 0,
  username: "Agent IA",
  email: null,
  user_role: "agent_ia",
  isAgentIA: true,
};

const hashAdminConversationId = (value) => {
  const text = String(value || "agent-ia");
  let hash = 0;
  for (let i = 0; i < text.length; i += 1) {
    hash = (hash * 31 + text.charCodeAt(i)) >>> 0;
  }
  return -Number(hash || 1);
};

const isOwnerUser = (user) =>
  String(user?.user_role || user?.role || "").trim().toLowerCase().includes("owner");

const formatAgentIAMessageForAdmin = (message) => {
  const role = String(message?.role || "").trim().toLowerCase();
  const user = message?.user || null;
  const sender = role === "assistant" ? AGENT_IA_PARTICIPANT : user;

  return {
    id: message?.id || null,
    text: message?.text || null,
    messageType: "text",
    preview: message?.text || "Message Agent IA",
    sender,
    attachment: null,
    locationLat: null,
    locationLng: null,
    locationLabel: null,
    isRead: true,
    role,
    intent: message?.intent || null,
    effectiveIntent: message?.effectiveIntent || null,
    responseStyle: message?.responseStyle || null,
    aiUsed: message?.aiUsed === true,
    createdAt: message?.clientTimestamp || message?.createdAt || null,
    updatedAt: message?.updatedAt || null,
  };
};

const buildAgentIAConversations = async (query = {}, messageLimit = 120) => {
  const where = {};
  if (query.user) where.user = Number(query.user);
  if (query.sessionId) where.sessionId = String(query.sessionId);
  if (query.interactionId) where.interactionId = String(query.interactionId);

  const rows = await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).findMany({
    where,
    populate: ["user"],
    orderBy: { createdAt: "desc" },
    limit: 2000,
  });

  const grouped = new Map();
  for (const row of rows) {
    const userId = Number(row?.user?.id || row?.user || 0);
    const sessionId = String(row?.sessionId || "default");
    const key = `${userId}:${sessionId}`;
    if (!grouped.has(key)) grouped.set(key, []);
    grouped.get(key).push(row);
  }

  return Array.from(grouped.entries()).map(([key, group]) => {
    const sortedAsc = group
      .slice()
      .sort(
        (a, b) =>
          new Date(a.clientTimestamp || a.createdAt || 0).getTime() -
          new Date(b.clientTimestamp || b.createdAt || 0).getTime()
      );
    const limited = sortedAsc.slice(-messageLimit);
    const latest = sortedAsc[sortedAsc.length - 1] || {};
    const user = latest.user || group.find((item) => item.user)?.user || null;
    const userIsOwner = isOwnerUser(user);
    const messages = limited.map(formatAgentIAMessageForAdmin);
    const lastMessage = messages[messages.length - 1] || null;
    const sessionId = latest.sessionId || group[0]?.sessionId || "default";

    return {
      id: hashAdminConversationId(key),
      conversationType: "agent_ia",
      source: "agent_ia",
      sessionId,
      student: userIsOwner ? AGENT_IA_PARTICIPANT : user,
      owner: userIsOwner ? user : AGENT_IA_PARTICIPANT,
      participants: [user, AGENT_IA_PARTICIPANT].filter(Boolean),
      logement: {
        id: null,
        title: "Assistant SmartStay",
      },
      messages,
      messagesCount: group.length,
      loadedMessagesCount: messages.length,
      unreadCount: 0,
      lastMessage,
      lastMessagePreview: lastMessage?.preview || "Conversation Agent IA",
      lastMessageAt:
        latest.clientTimestamp || latest.createdAt || latest.updatedAt || null,
      createdAt: sortedAsc[0]?.clientTimestamp || sortedAsc[0]?.createdAt || null,
      updatedAt: latest.updatedAt || latest.createdAt || null,
    };
  });
};

const ROOMMATE_MESSAGE_POPULATE = {
  sender: true,
  attachment: true,
};

const formatRoommateMessageForAdmin = (message) => {
  const base = formatAdminMessage({
    ...message,
    messageType: null,
  });
  return {
    ...base,
    source: "roommate",
    chatId: Number(message?.chat?.id || message?.chat || 0) || null,
  };
};

const buildRoommateConversations = async (query = {}, messageLimit = 120, scope = null) => {
  const where = {};
  if (query.student || query.user) {
    where.users = { id: Number(query.student || query.user) };
  }

  const chats = await strapi.db.query(ROOMMATE_CHAT_ENTITY).findMany({
    where,
    populate: {
      users: true,
      colocationPost: true,
      contactRequestedBy: true,
      blockedBy: true,
      blockedUser: true,
    },
    orderBy: { lastMessageAt: "desc" },
    limit: 1000,
  });

  const scopedChats = !scope || scope.isSuperAdmin
    ? chats
    : chats.filter((chat) => {
        const post = chat?.colocationPost || {};
        const zone =
          normalizeZone(post.zone) ||
          deriveZoneFromGeo({
            wilaya: post.wilaya,
            city: post.city,
            location: post.city,
          });
        return zone && zone === scope.zone;
      });

  const result = [];
  for (const chat of scopedChats) {
    const chatId = Number(chat?.id || 0);
    if (!chatId) continue;

    const [latestMessagesDesc, totalMessages, unreadCount] = await Promise.all([
      strapi.db.query(ROOMMATE_MESSAGE_ENTITY).findMany({
        where: { chat: chatId },
        populate: ROOMMATE_MESSAGE_POPULATE,
        orderBy: { createdAt: "desc" },
        limit: messageLimit,
      }),
      strapi.db.query(ROOMMATE_MESSAGE_ENTITY).count({
        where: { chat: chatId },
      }),
      strapi.db.query(ROOMMATE_MESSAGE_ENTITY).count({
        where: { chat: chatId, isRead: false },
      }),
    ]);

    const users = Array.isArray(chat.users) ? chat.users : [];
    const firstUser = users[0] || null;
    const secondUser = users[1] || null;
    const messages = latestMessagesDesc
      .slice()
      .reverse()
      .map(formatRoommateMessageForAdmin);
    const lastMessage = messages[messages.length - 1] || null;
    const post = chat.colocationPost || {};
    const subject = [
      post.city || null,
      post.logementType || "colocation",
      post.budget ? `${post.budget} DT` : null,
    ]
      .filter(Boolean)
      .join(" - ");

    result.push({
      id: -1000000 - chatId,
      realChatId: chatId,
      conversationType: "roommate",
      source: "roommate",
      student: firstUser,
      owner: secondUser,
      users,
      participants: users,
      logement: {
        id: Number(post.id || 0) || null,
        title: subject || "Chat colocation",
        city: post.city || null,
        wilaya: post.wilaya || null,
        budget: post.budget || null,
        logementType: post.logementType || null,
      },
      contactStatus: chat.contactStatus || null,
      contactRequestedBy: chat.contactRequestedBy || null,
      contactRequestMessage: chat.contactRequestMessage || null,
      contactResponseMessage: chat.contactResponseMessage || null,
      contactRespondedAt: chat.contactRespondedAt || null,
      blockedBy: chat.blockedBy || null,
      blockedUser: chat.blockedUser || null,
      blockedAt: chat.blockedAt || null,
      messages,
      messagesCount: totalMessages,
      loadedMessagesCount: messages.length,
      unreadCount,
      lastMessage,
      lastMessagePreview: lastMessage?.preview || chat.lastMessage || "Chat colocation",
      lastMessageAt:
        lastMessage?.createdAt ||
        chat.lastMessageAt ||
        chat.updatedAt ||
        chat.createdAt,
      createdAt: chat.createdAt || null,
      updatedAt: chat.updatedAt || null,
    });
  }

  return result;
};

const enrichAdminConversationWithMessages = async (conversation, messageLimit) => {
  const conversationId = Number(conversation?.id || 0);
  if (!conversationId) return conversation;

  const [latestMessagesDesc, totalMessages, unreadCount] = await Promise.all([
    strapi.db.query(MESSAGE_ENTITY).findMany({
      where: { conversation: conversationId },
      populate: ADMIN_MESSAGE_POPULATE,
      orderBy: { createdAt: "desc" },
      limit: messageLimit,
    }),
    strapi.db.query(MESSAGE_ENTITY).count({
      where: { conversation: conversationId },
    }),
    strapi.db.query(MESSAGE_ENTITY).count({
      where: { conversation: conversationId, isRead: false },
    }),
  ]);

  const latestMessage = latestMessagesDesc[0] || null;
  const messages = latestMessagesDesc
    .slice()
    .reverse()
    .map(formatAdminMessage);
  const formattedLastMessage = latestMessage ? formatAdminMessage(latestMessage) : null;

  return {
    ...conversation,
    messages,
    messagesCount: totalMessages,
    loadedMessagesCount: messages.length,
    unreadCount,
    lastMessage: formattedLastMessage || conversation.lastMessage || null,
    lastMessagePreview: formattedLastMessage
      ? formattedLastMessage.preview
      : String(conversation.lastMessage || "").trim(),
    lastMessageAt:
      formattedLastMessage?.createdAt ||
      conversation.lastMessageAt ||
      conversation.updatedAt ||
      conversation.createdAt,
  };
};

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

const listScopedLogementIds = async (scope) => {
  const logements = await strapi.db.query(LOGEMENT_ENTITY).findMany({
    where: withZoneConstraint(scope, {}),
    select: ["id"],
    limit: 100000,
  });
  return logements.map((item) => Number(item.id)).filter(Boolean);
};

const listManagedUserIdsByScope = async (scope) => {
  if (scope.isSuperAdmin) {
    return null;
  }

  if (!scope.zone) {
    return [];
  }

  const userIds = new Set();

  const owners = await strapi.db.query(OWNER_ENTITY).findMany({
    where: { owner_zone: scope.zone },
    select: ["id"],
    populate: {
      user: {
        select: ["id"],
      },
    },
    limit: 100000,
  });
  for (const owner of owners) {
    const ownerUserId = Number(owner?.user?.id || owner?.user || 0);
    if (ownerUserId > 0) userIds.add(ownerUserId);
  }

  const logementIds = await listScopedLogementIds(scope);
  if (!logementIds.length) {
    return Array.from(userIds);
  }

  const conversations = await strapi.db.query(CONVERSATION_ENTITY).findMany({
    where: { logement: { $in: logementIds } },
    select: ["id"],
    populate: {
      student: { select: ["id"] },
      owner: { select: ["id"] },
    },
    limit: 100000,
  });

  for (const conversation of conversations) {
    const studentUserId = Number(conversation?.student?.id || conversation?.student || 0);
    const ownerUserId = Number(conversation?.owner?.id || conversation?.owner || 0);
    if (studentUserId > 0) userIds.add(studentUserId);
    if (ownerUserId > 0) userIds.add(ownerUserId);
  }

  return Array.from(userIds);
};

const ensureUserCanBeManagedByScope = async (scope, targetUser) => {
  if (scope.isSuperAdmin) return true;

  if (!targetUser) {
    throw new Error("Utilisateur introuvable");
  }

  if (isAdminLikeRole(targetUser.user_role) || isAdminLikeRole(targetUser.admin_role)) {
    throw new ForbiddenError("Un admin de zone ne peut pas gerer les comptes admin");
  }

  const managedIds = await listManagedUserIdsByScope(scope);
  if (!managedIds?.includes(Number(targetUser.id))) {
    throw new ForbiddenError("Acces interdit hors de votre zone");
  }

  return true;
};

const parseDashboardPeriod = (query = {}) => {
  const now = new Date();
  const startOfToday = new Date(now);
  startOfToday.setHours(0, 0, 0, 0);

  const periodRaw = String(query.range || query.period || "7d").trim().toLowerCase();
  const fromRaw = query.from ? new Date(String(query.from)) : null;
  const toRaw = query.to ? new Date(String(query.to)) : null;

  if (
    (periodRaw === "custom" || (fromRaw && toRaw)) &&
    fromRaw instanceof Date &&
    !Number.isNaN(fromRaw.getTime()) &&
    toRaw instanceof Date &&
    !Number.isNaN(toRaw.getTime())
  ) {
    const from = new Date(fromRaw);
    const to = new Date(toRaw);
    from.setHours(0, 0, 0, 0);
    to.setHours(23, 59, 59, 999);
    const durationMs = Math.max(to.getTime() - from.getTime(), 24 * 60 * 60 * 1000);
    const prevTo = new Date(from.getTime());
    const prevFrom = new Date(from.getTime() - durationMs);
    return {
      periodKey: "custom",
      currentStart: from,
      currentEnd: new Date(Math.min(to.getTime(), now.getTime())),
      previousStart: prevFrom,
      previousEnd: prevTo,
      bucketDays: Math.min(Math.max(Math.ceil(durationMs / (24 * 60 * 60 * 1000)), 1), 60),
    };
  }

  const byPeriod = {
    today: 1,
    "7d": 7,
    "30d": 30,
  };
  const days = byPeriod[periodRaw] || 7;
  const currentStart = new Date(startOfToday);
  currentStart.setDate(currentStart.getDate() - (days - 1));
  const previousEnd = new Date(currentStart);
  const previousStart = new Date(previousEnd);
  previousStart.setDate(previousStart.getDate() - days);

  return {
    periodKey: byPeriod[periodRaw] ? periodRaw : "7d",
    currentStart,
    currentEnd: now,
    previousStart,
    previousEnd,
    bucketDays: days,
  };
};

const buildDailyBuckets = ({ startDate, days }) => {
  const safeDays = Math.max(1, Math.min(days || 7, 60));
  const start = new Date(startDate);
  start.setHours(0, 0, 0, 0);
  const ranges = [];
  for (let i = 0; i < safeDays; i += 1) {
    const bucketStart = new Date(start);
    bucketStart.setDate(start.getDate() + i);
    const bucketEnd = new Date(bucketStart);
    bucketEnd.setDate(bucketStart.getDate() + 1);
    ranges.push({
      start: bucketStart,
      end: bucketEnd,
      date: bucketStart.toISOString().slice(0, 10),
      label: `${String(bucketStart.getDate()).padStart(2, "0")}/${String(
        bucketStart.getMonth() + 1
      ).padStart(2, "0")}`,
      timestamp: bucketStart.toISOString(),
    });
  }
  return ranges;
};

const computeRatePercent = (numerator, denominator) => {
  const safeDenominator = Number(denominator || 0);
  if (safeDenominator <= 0) return 0;
  return Math.round((Number(numerator || 0) / safeDenominator) * 100);
};

const buildSmartInsights = ({
  pendingLogements = 0,
  rejectionRatePercent = 0,
  newUsers = 0,
  previousNewUsers = 0,
  approvedDelta = 0,
}) => {
  const insights = [];

  if (pendingLogements > 0) {
    insights.push({
      type: "warning",
      message: `${pendingLogements} approbations en attente.`,
      recommendation: "Traitez la file de modération pour éviter les retards.",
    });
  } else {
    insights.push({
      type: "good",
      message: "No pending approvals. System stable.",
      recommendation: "Continue monitoring activity.",
    });
  }

  if (rejectionRatePercent > 50) {
    insights.push({
      type: "critical",
      message: "High rejection rate detected.",
      recommendation: "Audit rejection reasons and listing quality requirements.",
    });
  } else if (rejectionRatePercent > 30) {
    insights.push({
      type: "warning",
      message: "High rejection rate detected.",
      recommendation: "Review listing quality checks and validation guidelines.",
    });
  }

  if (newUsers > previousNewUsers) {
    insights.push({
      type: "good",
      message: "Strong user growth this week.",
      recommendation: "Capitalize on acquisition momentum with onboarding follow-up.",
    });
  }

  if (approvedDelta > 0) {
    insights.push({
      type: "good",
      message: "Approval performance improved.",
      recommendation: "Maintain current moderation throughput.",
    });
  }

  if (!insights.length) {
    insights.push({
      type: "good",
      message: "System performance is stable this week.",
    });
  }

  return insights;
};

const sendAdminCreationEmail = async (user, plainPassword) => {
  const email = String(user?.email || "").trim().toLowerCase();
  if (!email || !plainPassword) return;

  const displayName = user?.username || email;
  const adminZone = user?.admin_zone ? `Zone: ${user.admin_zone}` : "Toutes zones";
  const adminRole = String(user?.user_role || "").toLowerCase() === "super_admin"
    ? "Super Admin"
    : "Admin";

  await sendSmartStayEmail({
    to: email,
    subject: "Votre compte admin SmartStay a été créé",
    preheader: "Identifiants administrateur SmartStay",
    badge: "Administration SmartStay",
    title: "Compte administrateur prêt",
    greeting: `Bonjour ${displayName},`,
    intro: `Votre compte ${adminRole} SmartStay est prêt. Connectez-vous puis modifiez votre mot de passe dès que possible.`,
    highlights: [`Email: ${email}`, `Mot de passe temporaire: ${plainPassword}`, adminZone],
    note: "Pour des raisons de sécurité, changez ce mot de passe immédiatement après la première connexion.",
    footer: "SmartStay • Console d'administration",
  });
};

const sendAccountStatusEmail = async ({
  user,
  blocked,
  changedByRole = null,
  reason = null,
}) => {
  const email = String(user?.email || "").trim().toLowerCase();
  if (!email) return;

  const isAdmin = isAdminLikeRole(user?.user_role) || isAdminLikeRole(user?.admin_role);
  const accountType = isAdmin ? "administrateur" : "utilisateur";
  const statusLabel = blocked ? "désactivé" : "réactivé";
  const changedBySuperAdmin = String(changedByRole || "").toLowerCase() === "super_admin";
  const normalizedReason = reason ? String(reason).trim() : "";

  if (isAdmin && changedBySuperAdmin) {
    const adminAction = blocked ? "désactivé" : "activé";
    await sendSmartStayEmail({
      to: email,
      subject: `Compte admin ${adminAction} - SmartStay`,
      preheader: `Votre compte admin a été ${adminAction}`,
      badge: "Sécurité Admin",
      title: `Compte admin ${adminAction}`,
      greeting: `Bonjour ${user?.username || email},`,
      intro: `Votre compte administrateur SmartStay a été ${adminAction} par le Super Admin.`,
      highlights: normalizedReason ? [`Motif: ${normalizedReason}`] : [],
      note: "Si vous pensez qu'il s'agit d'une erreur, contactez le support SmartStay.",
      footer: "SmartStay • Sécurité administration",
    });
    return;
  }

  await sendSmartStayEmail({
    to: email,
    subject: `Compte ${statusLabel} - SmartStay`,
    preheader: `Mise à jour du statut de votre compte ${accountType}`,
    badge: "Sécurité Compte",
    title: `Compte ${statusLabel}`,
    greeting: `Bonjour ${user?.username || email},`,
    intro: `Votre compte ${accountType} SmartStay a été ${statusLabel}.`,
    highlights: normalizedReason ? [`Motif: ${normalizedReason}`] : [],
    note: "Si vous pensez qu'il s'agit d'une erreur, contactez le support SmartStay.",
    footer: "SmartStay • Sécurité des comptes",
  });
};

const sendAccountDeletionEmail = async ({ user, reason }) => {
  const email = String(user?.email || "").trim().toLowerCase();
  if (!email) return;

  const normalizedReason = normalizeActionReason(reason);
  const isAdmin = isAdminLikeRole(user?.user_role) || isAdminLikeRole(user?.admin_role);
  const accountType = isAdmin ? "administrateur" : "utilisateur";

  await sendSmartStayEmail({
    to: email,
    subject: "Compte supprimé - SmartStay",
    preheader: "Notification de suppression de compte",
    badge: "Administration SmartStay",
    title: "Compte supprimé",
    greeting: `Bonjour ${user?.username || email},`,
    intro: `Votre compte ${accountType} SmartStay a été supprimé par l'administration.`,
    highlights: [`Motif: ${normalizedReason}`],
    note: "Si vous pensez qu'il s'agit d'une erreur, contactez le support SmartStay.",
    footer: "SmartStay • Gouvernance & conformité",
  });
};

const sendAccountUpdatedEmail = async ({ previousUser, updatedUser }) => {
  const email = String(updatedUser?.email || previousUser?.email || "").trim().toLowerCase();
  if (!email) return;

  const role = String(updatedUser?.user_role || previousUser?.user_role || "").trim().toLowerCase();
  const accountType =
    role === "owner"
      ? "propriétaire"
      : role === "student"
      ? "étudiant"
      : role === "admin" || role === "super_admin"
      ? "administrateur"
      : "utilisateur";

  const highlights = [];
  if (updatedUser?.username && updatedUser.username !== previousUser?.username) {
    highlights.push(`Nouveau nom d'utilisateur: ${updatedUser.username}`);
  }
  if (updatedUser?.email && updatedUser.email !== previousUser?.email) {
    highlights.push(`Nouvel email: ${updatedUser.email}`);
  }
  if (updatedUser?.phone && updatedUser.phone !== previousUser?.phone) {
    highlights.push(`Nouveau téléphone: ${updatedUser.phone}`);
  }
  if (updatedUser?.address && updatedUser.address !== previousUser?.address) {
    highlights.push(`Nouvelle adresse: ${updatedUser.address}`);
  }
  if (
    (role === "admin" || role === "super_admin") &&
    updatedUser?.admin_zone &&
    updatedUser.admin_zone !== previousUser?.admin_zone
  ) {
    highlights.push(`Nouvelle zone admin: ${updatedUser.admin_zone}`);
  }

  await sendSmartStayEmail({
    to: email,
    subject: "Compte mis à jour - SmartStay",
    preheader: "Vos informations de compte ont été modifiées",
    badge: "Sécurité Compte",
    title: "Mise à jour de compte",
    greeting: `Bonjour ${updatedUser?.username || previousUser?.username || email},`,
    intro: `Les informations de votre compte ${accountType} SmartStay ont été mises à jour.`,
    highlights: highlights.length ? highlights : ["Des informations de profil ont été modifiées."],
    note: "Si vous n'êtes pas à l'origine de cette modification, contactez immédiatement le support.",
    footer: "SmartStay • Sécurité des comptes",
  });
};

const DASHBOARD_CACHE_TTL_MS = 60 * 1000;
const dashboardCache = new Map();

const makeDashboardCacheKey = ({ scope, query }) => {
  const role = scope?.isSuperAdmin ? "super_admin" : "admin";
  const zone = scope?.zone || "none";
  const userId = Number(scope?.user?.id || 0);
  const range = String(query?.range || query?.period || "7d").trim().toLowerCase();
  const from = String(query?.from || "").trim();
  const to = String(query?.to || "").trim();
  const refresh = String(query?._refresh || query?.refresh || "").trim();
  return `${role}|${zone}|${userId}|${range}|${from}|${to}|${refresh}`;
};

const getCachedDashboard = (key) => {
  const cached = dashboardCache.get(key);
  if (!cached) return null;
  if (Date.now() - cached.createdAt > DASHBOARD_CACHE_TTL_MS) {
    dashboardCache.delete(key);
    return null;
  }
  return cached.payload;
};

const setCachedDashboard = (key, payload) => {
  dashboardCache.set(key, { createdAt: Date.now(), payload });
  if (dashboardCache.size > 150) {
    const oldestKey = dashboardCache.keys().next().value;
    if (oldestKey) dashboardCache.delete(oldestKey);
  }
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

      const entry = await strapi.entityService.create(ADMIN_LOG_ENTITY, {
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

      await strapi.db.query(USER_ENTITY).update({
        where: { id: Number(adminUserId) },
        data: { last_admin_activity_at: new Date() },
      }).catch(() => {});

      return entry;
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

  async getAuditLogs(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.status) where.status = String(query.status);
    if (query.action) where.action = { $containsi: String(query.action) };
    if (query.targetType) where.targetType = String(query.targetType);
    if (query.adminUser) where.adminUser = Number(query.adminUser);
    if (query.admin_zone) {
      const adminZoneWhere = { adminUser: { admin_zone: normalizeZone(query.admin_zone) } };
      if (where.adminUser && typeof where.adminUser !== "object") {
        const adminUserWhere = { adminUser: Number(where.adminUser) };
        delete where.adminUser;
        where.$and = [...(where.$and || []), adminUserWhere, adminZoneWhere];
      } else {
        where.$and = [...(where.$and || []), adminZoneWhere];
      }
    }
    if (query.search) {
      const searchText = String(query.search).trim();
      if (searchText) {
        where.$or = [
          { action: { $containsi: searchText } },
          { targetType: { $containsi: searchText } },
          { targetId: { $containsi: searchText } },
          { status: { $containsi: searchText } },
        ];
      }
    }
    if (query.date_from || query.date_to) {
      where.createdAt = {};
      if (query.date_from) where.createdAt.$gte = new Date(String(query.date_from));
      if (query.date_to) where.createdAt.$lte = new Date(String(query.date_to));
    }

    const total = await strapi.db.query(ADMIN_LOG_ENTITY).count({ where });
    const data = await strapi.db.query(ADMIN_LOG_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: {
        adminUser: {
          fields: [
            "id",
            "username",
            "email",
            "user_role",
            "admin_role",
            "admin_zone",
            "admin_status",
          ],
        },
      },
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async getActivity(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);

    const limit = Math.min(parseNumber(query.limit) || 5, 50);
    const start = Math.max(parseNumber(query.start) || 0, 0);
    const where = {
      action: { $in: ACTIVITY_ACTIONS },
    };

    if (!scope.isSuperAdmin) {
      where.adminUser = { admin_zone: scope.zone || null };
    }

    const total = await strapi.db.query(ADMIN_LOG_ENTITY).count({ where });
    const rows = await strapi.db.query(ADMIN_LOG_ENTITY).findMany({
      where,
      orderBy: { createdAt: "desc" },
      limit,
      offset: start,
      populate: {
        adminUser: {
          fields: ["id", "username", "email", "admin_zone"],
        },
      },
    });

    const data = rows
      .map((item) => ({
        id: item.id,
        action: normalizeActivityAction(item.action),
        targetType: item.targetType || null,
        targetId: item.targetId || null,
        details: item.details || {},
        createdAt: item.createdAt,
        adminUser: item.adminUser || null,
      }))
      .sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime());

    return {
      data,
      meta: buildMeta(total, start, limit),
    };
  },

  async getStats(options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    const logementWhere = withZoneConstraint(scope, {});
    const managedUserIds = scope.isSuperAdmin ? null : await listManagedUserIdsByScope(scope);
    const managedUsersWhere = scope.isSuperAdmin
      ? { user_role: { $in: ["student", "owner"] } }
      : managedUserIds?.length
      ? { id: { $in: managedUserIds }, user_role: { $in: ["student", "owner"] } }
      : { id: -1 };

    const [
      userCount,
      studentCount,
      ownerCount,
      adminCount,
      logementCount,
      reservationCount,
      reviewCount,
      reportCount,
      approvedLogementCount,
      rejectedLogementCount,
      nordCount,
      centreCount,
      sudCount,
    ] =
      await Promise.all([
        strapi.db.query(USER_ENTITY).count({ where: managedUsersWhere }),
        strapi.db.query(USER_ENTITY).count({
          where: { ...managedUsersWhere, user_role: "student" },
        }),
        strapi.db.query(USER_ENTITY).count({
          where: { ...managedUsersWhere, user_role: "owner" },
        }),
        scope.isSuperAdmin
          ? strapi.db.query(USER_ENTITY).count({
              where: { user_role: { $in: ["admin", "super_admin"] } },
            })
          : Promise.resolve(0),
        strapi.db.query(LOGEMENT_ENTITY).count({ where: logementWhere }),
        scope.isSuperAdmin ? strapi.db.query(RESERVATION_ENTITY).count() : Promise.resolve(0),
        scope.isSuperAdmin ? strapi.db.query(REVIEW_ENTITY).count() : Promise.resolve(0),
        scope.isSuperAdmin ? strapi.db.query(REPORT_ENTITY).count() : Promise.resolve(0),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, { moderationStatus: "approved" }),
        }),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, { moderationStatus: "rejected" }),
        }),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, { zone: "nord" }),
        }),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, { zone: "centre" }),
        }),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, { zone: "sud" }),
        }),
      ]);

    return {
      userCount,
      studentCount,
      ownerCount,
      adminCount,
      logementCount,
      approvedLogementCount,
      rejectedLogementCount,
      reservationCount,
      reviewCount,
      reportCount,
      listingsPerZone: {
        nord: nordCount,
        centre: centreCount,
        sud: sudCount,
      },
    };
  },

  async getDashboard(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    const cacheKey = makeDashboardCacheKey({
      scope: { ...scope, user: options.actorUser || null },
      query,
    });
    const cached = getCachedDashboard(cacheKey);
    if (cached) {
      return cached;
    }

    const period = parseDashboardPeriod(query);
    const currentRange = { $gte: period.currentStart, $lt: period.currentEnd };
    const previousRange = { $gte: period.previousStart, $lt: period.previousEnd };
    const managedUserIds = scope.isSuperAdmin ? null : await listManagedUserIdsByScope(scope);
    const canUseManaged = !scope.isSuperAdmin && Array.isArray(managedUserIds) && managedUserIds.length > 0;
    const noManagedData = !scope.isSuperAdmin && !canUseManaged;
    const managedUsersWhere = scope.isSuperAdmin
      ? {}
      : canUseManaged
      ? { id: { $in: managedUserIds } }
      : { id: -1 };
    const adminInZoneWhere = scope.isSuperAdmin
      ? {}
      : scope.zone
      ? {
          user_role: { $in: ["admin", "super_admin"] },
          admin_zone: scope.zone,
        }
      : { id: -1 };
    const userScopeWhere = scope.isSuperAdmin
      ? {}
      : {
          $or: [managedUsersWhere, adminInZoneWhere],
        };
    const userAttributes = getExistingAttributes(USER_ENTITY);
    const activeUsersWhere = userAttributes.active
      ? {
          $and: [userScopeWhere, { $or: [{ blocked: false }, { active: true }] }],
        }
      : {
          $and: [userScopeWhere, { blocked: false }],
        };
    const logementsScopeWhere = withZoneConstraint(scope, {});
    const pendingLogementsWhere = withZoneConstraint(scope, {
      $or: [{ moderationStatus: "pending" }, { moderationStatus: { $null: true } }],
    });
    const approvedLogementsWhere = withZoneConstraint(scope, { moderationStatus: "approved" });
    const rejectedLogementsWhere = withZoneConstraint(scope, { moderationStatus: "rejected" });

    const [
      totalUsers,
      activeUsers,
      totalStudents,
      totalOwners,
      totalAdmins,
      totalLogements,
      pendingLogements,
      approvedLogements,
      rejectedLogements,
      newUsers,
      newLogements,
      previousNewLogements,
      previousNewUsers,
      previousApprovedCount,
      previousRejectedCount,
      rejectionLogs,
      recentActivityRows,
      recentUsers,
      recentLogements,
      pendingOwnerPublications,
      pendingColocationRequests,
      pendingLogementUpdateRequests,
      pendingLogementDeleteRequests,
      rawListingPayments,
    ] = await Promise.all([
      noManagedData ? Promise.resolve(0) : strapi.db.query(USER_ENTITY).count({ where: userScopeWhere }),
      noManagedData ? Promise.resolve(0) : strapi.db.query(USER_ENTITY).count({ where: activeUsersWhere }),
      noManagedData
        ? Promise.resolve(0)
        : strapi.db.query(USER_ENTITY).count({
            where: {
              $and: [userScopeWhere, { user_role: "student" }],
            },
          }),
      noManagedData
        ? Promise.resolve(0)
        : strapi.db.query(USER_ENTITY).count({
            where: {
              $and: [userScopeWhere, { user_role: { $in: ["owner", "proprietaire"] } }],
            },
          }),
      scope.isSuperAdmin
        ? strapi.db.query(USER_ENTITY).count({
            where: { user_role: { $in: ["admin", "super_admin"] } },
          })
        : scope.zone
        ? strapi.db.query(USER_ENTITY).count({
            where: {
              user_role: { $in: ["admin", "super_admin"] },
              admin_zone: scope.zone,
            },
          })
        : Promise.resolve(0),
      strapi.db.query(LOGEMENT_ENTITY).count({ where: logementsScopeWhere }),
      strapi.db.query(LOGEMENT_ENTITY).count({ where: pendingLogementsWhere }),
      strapi.db.query(LOGEMENT_ENTITY).count({ where: approvedLogementsWhere }),
      strapi.db.query(LOGEMENT_ENTITY).count({ where: rejectedLogementsWhere }),
      noManagedData
        ? Promise.resolve(0)
        : strapi.db.query(USER_ENTITY).count({
            where: {
              $and: [userScopeWhere, { createdAt: currentRange }],
            },
          }),
      strapi.db.query(LOGEMENT_ENTITY).count({
        where: withZoneConstraint(scope, {
          createdAt: currentRange,
        }),
      }),
      strapi.db.query(LOGEMENT_ENTITY).count({
        where: withZoneConstraint(scope, {
          createdAt: previousRange,
        }),
      }),
      noManagedData
        ? Promise.resolve(0)
        : strapi.db.query(USER_ENTITY).count({
            where: {
              $and: [userScopeWhere, { createdAt: previousRange }],
            },
          }),
      strapi.db.query(LOGEMENT_ENTITY).count({
        where: withZoneConstraint(scope, {
          moderationStatus: "approved",
          createdAt: previousRange,
        }),
      }),
      strapi.db.query(LOGEMENT_ENTITY).count({
        where: withZoneConstraint(scope, {
          moderationStatus: "rejected",
          createdAt: previousRange,
        }),
      }),
      strapi.db.query(ADMIN_LOG_ENTITY).findMany({
        where: scope.isSuperAdmin
          ? {
              action: { $in: ["LOGEMENT_REJECT", "PUBLICATION_REJECT"] },
              createdAt: currentRange,
            }
          : {
              action: { $in: ["LOGEMENT_REJECT", "PUBLICATION_REJECT"] },
              createdAt: currentRange,
              adminUser: { admin_zone: scope.zone || null },
            },
        limit: 300,
        orderBy: { createdAt: "desc" },
      }),
      strapi.db.query(ADMIN_LOG_ENTITY).findMany({
        where: scope.isSuperAdmin
          ? { action: { $in: ACTIVITY_ACTIONS } }
          : {
              action: { $in: ACTIVITY_ACTIONS },
              adminUser: { admin_zone: scope.zone || null },
            },
        limit: 5,
        orderBy: { createdAt: "desc" },
        populate: {
          adminUser: {
            fields: ["id", "email", "username", "admin_zone"],
          },
        },
      }),
      scope.isSuperAdmin
        ? strapi.db.query(USER_ENTITY).findMany({
            limit: 5,
            orderBy: { createdAt: "desc" },
          })
        : Promise.resolve([]),
      strapi.db.query(LOGEMENT_ENTITY).findMany({
        where: approvedLogementsWhere,
        limit: 5,
        orderBy: { createdAt: "desc" },
        populate: {
          owner: {
            populate: ["user"],
          },
        },
      }),
      strapi.db.query(PUBLICATION_ENTITY).findMany({
        where: withZoneConstraint(scope, { status: "pending" }),
        limit: 10,
        orderBy: { createdAt: "desc" },
        populate: {
          owner: {
            populate: ["user"],
          },
          images: true,
        },
      }),
      strapi.db.query(COLOCATION_POST_ENTITY).findMany({
        where: {
          $or: [
            { status: "pending" },
            {
              status: "active",
              moderationAction: { $in: ["update", "delete"] },
            },
          ],
        },
        limit: 30,
        orderBy: { createdAt: "desc" },
        populate: {
          user: {
            fields: ["id", "username", "email"],
          },
          student: {
            fields: ["id", "nom", "prenom"],
          },
        },
      }),
      strapi.db.query(LOGEMENT_UPDATE_ENTITY).findMany({
        where: {
          status: "pending",
          type: "update",
          ...(scope.isSuperAdmin ? {} : { zone: scope.zone || null }),
        },
        limit: 10,
        orderBy: { createdAt: "desc" },
        populate: {
          logement: {
            fields: ["id", "title", "city", "zone"],
            populate: {
              owner: {
                fields: ["id", "agencyName"],
                populate: {
                  user: {
                    fields: ["id", "username", "email"],
                  },
                },
              },
            },
          },
          owner: {
            fields: ["id", "agencyName"],
            populate: {
              user: {
                fields: ["id", "username", "email"],
              },
            },
          },
          newImage: {
            fields: ["id", "url"],
          },
        },
      }),
      strapi.db.query(LOGEMENT_UPDATE_ENTITY).findMany({
        where: {
          status: "pending",
          type: "delete",
          ...(scope.isSuperAdmin ? {} : { zone: scope.zone || null }),
        },
        limit: 10,
        orderBy: { createdAt: "desc" },
        populate: {
          logement: {
            fields: ["id", "title", "city", "zone"],
            populate: {
              owner: {
                fields: ["id", "agencyName"],
                populate: {
                  user: {
                    fields: ["id", "username", "email"],
                  },
                },
              },
            },
          },
          owner: {
            fields: ["id", "agencyName"],
            populate: {
              user: {
                fields: ["id", "username", "email"],
              },
            },
          },
        },
      }),
      strapi.db.query(PAYMENT_ENTITY).findMany({
        where: { kind: "listing_publication" },
        limit: 500,
        orderBy: { updatedAt: "desc" },
        populate: {
          owner: {
            populate: ["user"],
          },
          logement: {
            populate: {
              owner: {
                populate: ["user"],
              },
              images: true,
            },
          },
        },
      }),
    ]);

    const pendingStudentPublications = pendingColocationRequests
      .filter((publication) => {
        if (scope.isSuperAdmin) return true;
        const publicationZone = deriveZoneFromGeo({
          wilaya: publication?.wilaya,
          city: publication?.city,
        });
        return !!scope.zone && publicationZone === scope.zone;
      })
      .slice(0, 12);

    const scopedListingPayments = (rawListingPayments || []).filter((payment) =>
      isPaymentInDashboardScope(payment, scope)
    );
    const listingPaymentStats = scopedListingPayments.reduce(
      (acc, payment) => {
        const status = String(payment?.status || "pending").trim().toLowerCase();
        acc.total += 1;
        if (status === "succeeded") acc.paid += 1;
        else if (status === "rejected") acc.rejected += 1;
        else if (status === "failed") acc.failed += 1;
        else if (status === "cancelled") acc.cancelled += 1;
        else acc.pending += 1;
        return acc;
      },
      { total: 0, pending: 0, paid: 0, rejected: 0, failed: 0, cancelled: 0 }
    );
    const recentPaymentActivity = scopedListingPayments
      .map(mapPaymentToActivity)
      .filter(Boolean)
      .sort((a, b) => new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime())
      .slice(0, 10);

    const totalModerated = Number(approvedLogements || 0) + Number(rejectedLogements || 0);
    const approvalRate = computeRatePercent(approvedLogements, totalModerated);
    const rejectionRate = computeRatePercent(rejectedLogements, totalModerated);
    const approvedDelta = Number(approvedLogements || 0) - Number(previousApprovedCount || 0);
    const rejectedDelta = Number(rejectedLogements || 0) - Number(previousRejectedCount || 0);
    const usersDelta = Number(newUsers || 0) - Number(previousNewUsers || 0);
    const propertiesDelta = Number(newLogements || 0) - Number(previousNewLogements || 0);
    const usersGrowthPercent =
      Number(previousNewUsers || 0) > 0
        ? Math.round((usersDelta / Number(previousNewUsers || 0)) * 100)
        : Number(newUsers || 0) > 0
        ? 100
        : 0;
    const propertiesGrowthPercent =
      Number(previousNewLogements || 0) > 0
        ? Math.round((propertiesDelta / Number(previousNewLogements || 0)) * 100)
        : Number(newLogements || 0) > 0
        ? 100
        : 0;

    const rejectionBuckets = {
      "Photos non claires": 0,
      "Informations incorrectes": 0,
      "Deja loue": 0,
      "Contenu inapproprie": 0,
      Autre: 0,
    };
    for (const logItem of rejectionLogs) {
      const rawReason = String(logItem?.details?.reason || "").toLowerCase();
      if (!rawReason) {
        rejectionBuckets.Autre += 1;
        continue;
      }
      if (rawReason.includes("photo")) {
        rejectionBuckets["Photos non claires"] += 1;
      } else if (rawReason.includes("incorrect")) {
        rejectionBuckets["Informations incorrectes"] += 1;
      } else if (
        rawReason.includes("deja lou") ||
        rawReason.includes("déjà lou") ||
        rawReason.includes("occupe")
      ) {
        rejectionBuckets["Deja loue"] += 1;
      } else if (rawReason.includes("inappropr")) {
        rejectionBuckets["Contenu inapproprie"] += 1;
      } else {
        rejectionBuckets.Autre += 1;
      }
    }
    const totalRejections = Object.values(rejectionBuckets).reduce((sum, value) => sum + Number(value || 0), 0);
    const rejectionAnalysis = Object.entries(rejectionBuckets)
      .map(([reason, count]) => ({
        reason,
        count: Number(count || 0),
        percentage: totalRejections > 0 ? Math.round((Number(count || 0) / totalRejections) * 100) : 0,
      }))
      .sort((a, b) => b.count - a.count);

    const dailyRanges = buildDailyBuckets({
      startDate: period.currentStart,
      days: period.bucketDays,
    });
    const [usersDaily, logementsDaily, approvedDaily, rejectedDaily] = await Promise.all([
      Promise.all(
        dailyRanges.map((bucket) =>
          noManagedData
            ? Promise.resolve(0)
            : strapi.db.query(USER_ENTITY).count({
                where: {
                  $and: [userScopeWhere, { createdAt: { $gte: bucket.start, $lt: bucket.end } }],
                },
              })
        )
      ),
      Promise.all(
        dailyRanges.map((bucket) =>
          strapi.db.query(LOGEMENT_ENTITY).count({
            where: withZoneConstraint(scope, {
              createdAt: { $gte: bucket.start, $lt: bucket.end },
            }),
          })
        )
      ),
      Promise.all(
        dailyRanges.map((bucket) =>
          strapi.db.query(LOGEMENT_ENTITY).count({
            where: withZoneConstraint(scope, {
              moderationStatus: "approved",
              createdAt: { $gte: bucket.start, $lt: bucket.end },
            }),
          })
        )
      ),
      Promise.all(
        dailyRanges.map((bucket) =>
          strapi.db.query(LOGEMENT_ENTITY).count({
            where: withZoneConstraint(scope, {
              moderationStatus: "rejected",
              createdAt: { $gte: bucket.start, $lt: bucket.end },
            }),
          })
        )
      ),
    ]);
    const evolution = dailyRanges
      .map((bucket, index) => ({
        date: bucket.date,
        usersCount: Number(usersDaily[index] || 0),
        logementsCount: Number(logementsDaily[index] || 0),
        approvedCount: Number(approvedDaily[index] || 0),
        rejectedCount: Number(rejectedDaily[index] || 0),
      }))
      .sort((a, b) => a.date.localeCompare(b.date));

    const zoneKeys = scope.isSuperAdmin ? ["nord", "centre", "sud"] : scope.zone ? [scope.zone] : [];
    const zoneLabel = { nord: "Nord", centre: "Centre", sud: "Sud" };
    const zoneStats = [];
    for (const zone of zoneKeys) {
      const zoneUserWhere = scope.isSuperAdmin
        ? {
            $or: [
              { admin_zone: zone, user_role: { $in: ["admin", "super_admin"] } },
              {
                id: {
                  $in: await listManagedUserIdsByScope({
                    ...scope,
                    isSuperAdmin: false,
                    zone,
                  }),
                },
              },
            ],
          }
        : userScopeWhere;
      const [usersCount, activeLogements, zonePending, zoneApproved, zoneRejected] = await Promise.all([
        strapi.db.query(USER_ENTITY).count({ where: zoneUserWhere }),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, {
            zone,
            moderationStatus: "approved",
          }),
        }),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, {
            zone,
            $or: [{ moderationStatus: "pending" }, { moderationStatus: { $null: true } }],
          }),
        }),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, {
            zone,
            moderationStatus: "approved",
          }),
        }),
        strapi.db.query(LOGEMENT_ENTITY).count({
          where: withZoneConstraint(scope, {
            zone,
            moderationStatus: "rejected",
          }),
        }),
      ]);
      zoneStats.push({
        zoneName: zoneLabel[zone] || zone,
        usersCount: Number(usersCount || 0),
        activeLogements: Number(activeLogements || 0),
        pendingLogements: Number(zonePending || 0),
        approvedLogements: Number(zoneApproved || 0),
        rejectedLogements: Number(zoneRejected || 0),
      });
    }

    const adminActivity = recentActivityRows.map((item) => ({
        type: normalizeActivityAction(item.action),
        label: getActivityLabel(item.action),
        date: item.createdAt,
        targetType: item.targetType || null,
        targetName: item?.details?.targetName || item?.details?.title || item?.details?.logementTitle || null,
        adminEmail: item?.adminUser?.email || null,
        reason: item?.details?.reason || null,
        createdAt: item.createdAt,
      }));
    const recentActivity = [...adminActivity, ...recentPaymentActivity]
      .sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime())
      .slice(0, 5);

    const insights = buildSmartInsights({
      pendingLogements,
      rejectionRatePercent: rejectionRate,
      newUsers,
      previousNewUsers,
      approvedDelta,
    });

    const stats = {
      totalUsers: Number(totalUsers || 0),
      activeUsers: Number(activeUsers || 0),
      totalStudents: Number(totalStudents || 0),
      totalOwners: Number(totalOwners || 0),
      totalAdmins: Number(totalAdmins || 0),
      totalLogements: Number(totalLogements || 0),
      pendingLogements: Number(pendingLogements || 0),
      approvedLogements: Number(approvedLogements || 0),
      rejectedLogements: Number(rejectedLogements || 0),
      newUsers: Number(newUsers || 0),
      newLogements: Number(newLogements || 0),
      approvalRate,
      rejectionRate,
      pendingPayments: listingPaymentStats.pending,
      paidPayments: listingPaymentStats.paid,
      rejectedPayments: listingPaymentStats.rejected,
      failedPayments: listingPaymentStats.failed,
      cancelledPayments: listingPaymentStats.cancelled,
    };

    const chart = {
      labels: evolution.map((item) => item.date),
      users: evolution.map((item) => item.usersCount),
      properties: evolution.map((item) => item.logementsCount),
    };

    const evolutionSummary = {
      usersGrowth: usersGrowthPercent,
      propertiesGrowth: propertiesGrowthPercent,
      validationRate: approvalRate,
    };

    const zones = {
      north: { active: 0, pending: 0, rejected: 0 },
      center: { active: 0, pending: 0, rejected: 0 },
      south: { active: 0, pending: 0, rejected: 0 },
    };
    for (const item of zoneStats) {
      const key = String(item.zoneName || "").toLowerCase();
      if (key === "nord") {
        zones.north = {
          active: Number(item.activeLogements || 0),
          pending: Number(item.pendingLogements || 0),
          rejected: Number(item.rejectedLogements || 0),
        };
      } else if (key === "centre") {
        zones.center = {
          active: Number(item.activeLogements || 0),
          pending: Number(item.pendingLogements || 0),
          rejected: Number(item.rejectedLogements || 0),
        };
      } else if (key === "sud") {
        zones.south = {
          active: Number(item.activeLogements || 0),
          pending: Number(item.pendingLogements || 0),
          rejected: Number(item.rejectedLogements || 0),
        };
      }
    }

    const response = {
      summary: {
        activeUsers: stats.activeUsers,
        newUsers: stats.newUsers,
        newProperties: stats.newLogements,
        pending: stats.pendingLogements,
        approved: stats.approvedLogements,
        rejected: stats.rejectedLogements,
        pendingPayments: stats.pendingPayments,
        paidPayments: stats.paidPayments,
        rejectedPayments: stats.rejectedPayments,
        approvalRate: stats.approvalRate,
        rejectionRate: stats.rejectionRate,
      },
      chart,
      evolution: evolutionSummary,
      zones,
      recentActivity: recentActivity.map((item) => ({
        type: item.type,
        label: item.label,
        date: item.date,
      })),
    };
    const payload = {
      ...response,
      adminScope: {
        role: scope.isSuperAdmin ? "super_admin" : "admin",
        zone: scope.zone || null,
        status: scope.adminStatus,
      },
      period: {
        key: period.periodKey,
        from: period.currentStart.toISOString(),
        to: period.currentEnd.toISOString(),
        previousFrom: period.previousStart.toISOString(),
        previousTo: period.previousEnd.toISOString(),
        bucketDays: period.bucketDays,
      },
      stats,
      evolutionSeries: evolution,
      rejectionAnalysis,
      zoneStats,
      recentActivity,
      insights,
      recentUsers,
      recentLogements,
      pendingOwnerPublications,
      pendingColocationRequests: pendingStudentPublications,
      pendingLogementUpdateRequests,
      pendingLogementDeleteRequests,
      paymentStats: listingPaymentStats,
      recentPayments: recentPaymentActivity,
      kpiTrends: {
        usersDeltaWeek: usersDelta,
        studentsDeltaWeek: 0,
        propsDeltaWeek: Number(newLogements || 0),
        pendingDeltaToday: Number(pendingLogements || 0),
        approvedDeltaWeek: approvedDelta,
        rejectedDeltaWeek: rejectedDelta,
      },
      approvalInsight: {
        currentRatePercent: approvalRate,
        lastWeekRatePercent: computeRatePercent(
          previousApprovedCount,
          Number(previousApprovedCount || 0) + Number(previousRejectedCount || 0)
        ),
        rejectionRatePercent: rejectionRate,
      },
      actionRequired: {
        pendingLogements: Number(pendingLogements || 0),
        pendingPayments: listingPaymentStats.pending,
        urgentActions:
          Number(pendingLogements || 0) > 0 || listingPaymentStats.pending > 0
            ? Math.min(Number(pendingLogements || 0) + listingPaymentStats.pending, 5)
            : 0,
      },
      smartInsights: insights,
      smartInsight: insights[0]?.message || "Activite stable.",
      dashboardSections: {
        stats: {
          totalUsers: stats.totalUsers,
          newUsersLast7Days: stats.newUsers,
          studentUsers: stats.totalStudents,
          totalProps: stats.totalLogements,
          approvedLogements: stats.approvedLogements,
          rejectedLogements: stats.rejectedLogements,
          pendingLogements: stats.pendingLogements,
          pendingPayments: stats.pendingPayments,
          paidPayments: stats.paidPayments,
          rejectedPayments: stats.rejectedPayments,
          failedPayments: stats.failedPayments,
          cancelledPayments: stats.cancelledPayments,
          approvalRatePercent: stats.approvalRate,
          rejectionRatePercent: stats.rejectionRate,
          totalModerated: stats.approvedLogements + stats.rejectedLogements,
          lastWeekRatePercent: computeRatePercent(
            previousApprovedCount,
            Number(previousApprovedCount || 0) + Number(previousRejectedCount || 0)
          ),
          urgentActions:
            Number(pendingLogements || 0) > 0 || listingPaymentStats.pending > 0
              ? Math.min(Number(pendingLogements || 0) + listingPaymentStats.pending, 5)
              : 0,
          smartInsights: insights,
          smartInsight: insights[0]?.message || "Activite stable.",
        },
        period: {
          key: period.periodKey,
          from: period.currentStart.toISOString(),
          to: period.currentEnd.toISOString(),
          previousFrom: period.previousStart.toISOString(),
          previousTo: period.previousEnd.toISOString(),
          bucketDays: period.bucketDays,
        },
        evolution: {
          usersGrowthPercent,
          usersWeekCount: Number(newUsers || 0),
          usersPreviousWeekCount: Number(previousNewUsers || 0),
          logementsAddedWeek: Number(newLogements || 0),
          approvedWeek: Number(approvedLogements || 0),
          rejectedWeek: Number(rejectedLogements || 0),
          dayLabels: dailyRanges.map((item) => item.label),
          dayTimestamps: dailyRanges.map((item) => item.timestamp),
          usersDaily: evolution.map((item) => item.usersCount),
          logementsDaily: evolution.map((item) => item.logementsCount),
          approvedDaily: evolution.map((item) => item.approvedCount),
          rejectedDaily: evolution.map((item) => item.rejectedCount),
          usersVsPropertiesDaily: evolution.map((item) => ({
            date: item.date,
            usersCount: item.usersCount,
            logementsCount: item.logementsCount,
          })),
        },
        rejectionAnalysis: rejectionAnalysis.map((item) => ({
          reason: item.reason,
          count: item.count,
          percent: item.percentage,
        })),
      },
    };
    setCachedDashboard(cacheKey, payload);
    return payload;
  },

  async getDashboardStats(query = {}, options = {}) {
    const dashboard = await this.getDashboard(query, options);
    return dashboard.dashboardSections?.stats || {
      approvedLogements: dashboard.approvedLogementCount || 0,
      rejectedLogements: dashboard.rejectedLogementCount || 0,
      approvalRatePercent: 0,
      rejectionRatePercent: 0,
      totalModerated: 0,
    };
  },

  async getDashboardEvolution(query = {}, options = {}) {
    const dashboard = await this.getDashboard(query, options);
    return dashboard.dashboardSections?.evolution || dashboard.evolution || {};
  },

  async getDashboardRejectionAnalysis(query = {}, options = {}) {
    const dashboard = await this.getDashboard(query, options);
    return dashboard.dashboardSections?.rejectionAnalysis || dashboard.rejectionAnalysis || [];
  },

  async getUsers(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.user_role) where.user_role = query.user_role;
    if (query.admin_role) where.admin_role = String(query.admin_role);
    if (query.admin_zone) where.admin_zone = normalizeZone(query.admin_zone);
    if (query.admin_status) where.admin_status = String(query.admin_status);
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

    if (!scope.isSuperAdmin) {
      if (isAdminLikeRole(query.user_role) || isAdminLikeRole(query.admin_role)) {
        return { data: [], meta: buildMeta(0, start, limit) };
      }

      const managedIds = await listManagedUserIdsByScope(scope);
      if (!managedIds.length) {
        return { data: [], meta: buildMeta(0, start, limit) };
      }

      where.id = { $in: managedIds };
      where.user_role = where.user_role || { $in: ["student", "owner"] };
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

  async getUser(userId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const user = await strapi.db.query(USER_ENTITY).findOne({
      where: { id: Number(userId) },
      populate: ["role", "notifications", "owner", "etudiant"],
    });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }
    await ensureUserCanBeManagedByScope(scope, user);

    return user;
  },

  async createUser(data, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

    if (!data.password) {
      throw new Error("Le mot de passe est requis pour créer un utilisateur");
    }
    data.password = validatePasswordOrThrow(data.password);

    const nextUserRole = String(data?.user_role || "").trim().toLowerCase();
    if (nextUserRole === "super_admin") {
      data.admin_role = "super_admin";
      data.admin_status = data?.admin_status || "active";
    } else if (nextUserRole === "admin") {
      data.admin_role = String(data?.admin_role || "admin").trim().toLowerCase() === "super_admin"
        ? "super_admin"
        : "admin";
      data.admin_status = data?.admin_status || "active";
      data.admin_zone = normalizeZone(data?.admin_zone);
      if (!data.admin_zone) {
        throw new Error("La zone admin est obligatoire pour un compte admin");
      }
    }

    const payload = {
      provider: "local",
      confirmed: data.confirmed !== undefined ? !!data.confirmed : true,
      blocked: data.blocked !== undefined ? !!data.blocked : false,
      ...data,
    };

    const createdUser = await strapi.entityService.create(USER_ENTITY, {
      data: payload,
    });

    try {
      const createdRole = String(createdUser?.user_role || "").toLowerCase();
      if (createdRole === "admin" || createdRole === "super_admin") {
        await sendAdminCreationEmail(createdUser, data.password);
      }
    } catch (emailError) {
      strapi.log.error("Erreur envoi email création admin", emailError);
    }

    return createdUser;
  },

  async updateUser(userId, data, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const existingUser = await strapi.db.query(USER_ENTITY).findOne({
      where: { id: Number(userId) },
    });
    await ensureUserCanBeManagedByScope(scope, existingUser);

    const payload = filterDataByAttributes(USER_ENTITY, data);
    if (Object.prototype.hasOwnProperty.call(payload, "password")) {
      payload.password = validatePasswordOrThrow(payload.password);
    }
    if (!scope.isSuperAdmin) {
      delete payload.user_role;
      delete payload.admin_role;
      delete payload.admin_zone;
      delete payload.admin_status;
      delete payload.role;
    }
    if (Object.prototype.hasOwnProperty.call(payload, "admin_zone")) {
      payload.admin_zone = normalizeZone(payload.admin_zone);
    }
    if (Object.keys(payload).length === 0) {
      throw new Error("Aucune donnée valide fournie pour la mise à jour");
    }

    const user = await strapi.entityService.update(USER_ENTITY, Number(userId), {
      data: payload,
    });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    try {
      await sendAccountUpdatedEmail({
        previousUser: existingUser,
        updatedUser: user,
      });
    } catch (emailError) {
      strapi.log.error("Erreur email mise à jour compte", emailError);
    }

    return user;
  },

  async deleteUser(userId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);
    const reason = normalizeActionReason(options?.reason);

    const targetUserId = Number(userId);
    const actorUserId = Number(options?.actorUserId || 0);

    const user = await strapi.db.query(USER_ENTITY).findOne({ where: { id: targetUserId } });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }
    await ensureUserCanBeManagedByScope(scope, user);

    if (actorUserId > 0 && actorUserId === targetUserId) {
      throw new Error("Suppression de votre propre compte admin interdite");
    }

    if (scope.isSuperAdmin && ["admin", "super_admin"].includes(String(user.user_role || "").toLowerCase())) {
      const adminCount = await strapi.db.query(USER_ENTITY).count({
        where: { user_role: { $in: ["admin", "super_admin"] } },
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

    try {
      await sendAccountDeletionEmail({ user, reason });
    } catch (emailError) {
      strapi.log.error("Erreur email suppression compte", emailError);
    }

    return await strapi.entityService.delete(USER_ENTITY, targetUserId);
  },

  async setUserBlocked(userId, blocked, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);
    const normalizedBlocked = !!blocked;
    const reason = normalizedBlocked ? normalizeActionReason(options?.reason) : null;

    const user = await strapi.db.query(USER_ENTITY).findOne({
      where: { id: Number(userId) },
    });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }
    await ensureUserCanBeManagedByScope(scope, user);

    const normalizedRole = String(user.user_role || "").trim().toLowerCase();
    if (normalizedRole === "admin" || normalizedRole === "super_admin") {
      ensureSuperAdmin(scope);
      const updated = await updateEntity(USER_ENTITY, userId, {
        admin_status: normalizedBlocked ? "inactive" : "active",
      });
      try {
        await sendAccountStatusEmail({
          user: { ...user, ...updated },
          blocked: normalizedBlocked,
          changedByRole: scope.isSuperAdmin ? "super_admin" : "admin",
          reason,
        });
      } catch (emailError) {
        strapi.log.error("Erreur email statut compte admin", emailError);
      }
      return updated;
    }

    const updated = await updateEntity(USER_ENTITY, userId, { blocked: normalizedBlocked });
    try {
      await sendAccountStatusEmail({
        user: { ...user, ...updated },
        blocked: normalizedBlocked,
        changedByRole: scope.isSuperAdmin ? "super_admin" : "admin",
        reason,
      });
    } catch (emailError) {
      strapi.log.error("Erreur email statut compte utilisateur", emailError);
    }
    return updated;
  },

  async verifyOwner(userId, verified, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    let ownerProfile = await strapi.db.query(OWNER_ENTITY).findOne({ where: { user: Number(userId) } });

    if (!ownerProfile) {
      ownerProfile = await strapi.db.query(OWNER_ENTITY).findOne({ where: { id: Number(userId) } });
    }

    if (!ownerProfile) {
      throw new Error("Profil propriétaire introuvable");
    }
    if (!scope.isSuperAdmin) {
      const ownerZone = normalizeZone(ownerProfile.owner_zone);
      ensureZoneAllowed(scope, ownerZone);
    }

    return await strapi.entityService.update(OWNER_ENTITY, ownerProfile.id, {
      data: { verified: !!verified },
    });
  },

  async getLogements(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);

    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.city) where.city = query.city;
    if (query.wilaya) where.wilaya = query.wilaya;
    if (query.zone) where.zone = normalizeZone(query.zone);
    if (query.details) where.details = query.details;
    if (query.owner) where.owner = Number(query.owner);
    if (query.moderationStatus) {
      const requestedStatus = String(query.moderationStatus).trim().toLowerCase();
      if (requestedStatus == "pending") {
        where.$or = [{ moderationStatus: "pending" }, { moderationStatus: { $null: true } }];
      } else {
        where.moderationStatus = requestedStatus;
      }
    }
    if (query.availableNow !== undefined) {
      const availableNow = parseBoolean(query.availableNow);
      if (availableNow !== undefined) where.availableNow = availableNow;
    }

    if (query.search) {
      Object.assign(
        where,
        buildSearchFilter(query.search, ["title", "description", "city", "location", "wilaya", "zone"]) ||
            {}
      );
    }

    const scopedWhere = withZoneConstraint(scope, where);
    const total = await strapi.db.query(LOGEMENT_ENTITY).count({ where: scopedWhere });
    const data = await strapi.db.query(LOGEMENT_ENTITY).findMany({
      where: scopedWhere,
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

  async getLogement(logementId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);

    const logement = await strapi.db.query(LOGEMENT_ENTITY).findOne({
      where: { id: Number(logementId) },
      populate: ["owner.user", "reviews", "reservations", "favorites"],
    });

    if (!logement) {
      throw new Error("Logement introuvable");
    }
    const logementZone =
      normalizeZone(logement.zone) ||
      deriveZoneFromGeo({
        wilaya: logement.wilaya,
        city: logement.city,
        location: logement.location,
      });
    ensureZoneAllowed(scope, logementZone);

    return logement;
  },

  async createLogement(data, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);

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

    const zoneData = computeZoneAndWilaya(payload, data || {});
    payload.wilaya = zoneData.wilaya;
    payload.zone = zoneData.zone;
    if (!payload.zone) {
      throw new Error("Impossible de determiner la zone du logement");
    }
    ensureZoneAllowed(scope, payload.zone);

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

  async updateLogement(logementId, data, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);

    const existing = await strapi.db.query(LOGEMENT_ENTITY).findOne({
      where: { id: Number(logementId) },
      select: ["id", "city", "location", "wilaya", "zone"],
    });
    if (!existing) {
      throw new Error("Logement introuvable");
    }
    const existingZone =
      normalizeZone(existing.zone) ||
      deriveZoneFromGeo({
        wilaya: existing.wilaya,
        city: existing.city,
        location: existing.location,
      });
    ensureZoneAllowed(scope, existingZone);

    const payload = filterDataByAttributes(LOGEMENT_ENTITY, data);
    const zoneData = computeZoneAndWilaya(payload, existing);
    if (zoneData.wilaya) payload.wilaya = zoneData.wilaya;
    if (zoneData.zone) payload.zone = zoneData.zone;
    ensureZoneAllowed(scope, payload.zone || existingZone);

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

  async deleteLogement(logementId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);

    const logement = await strapi.db.query(LOGEMENT_ENTITY).findOne({ where: { id: Number(logementId) } });

    if (!logement) {
      throw new Error("Logement introuvable");
    }
    const logementZone =
      normalizeZone(logement.zone) ||
      deriveZoneFromGeo({
        wilaya: logement.wilaya,
        city: logement.city,
        location: logement.location,
      });
    ensureZoneAllowed(scope, logementZone);

    return await strapi.entityService.delete(LOGEMENT_ENTITY, Number(logementId));
  },

  async getLogementDeleteRequests(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const { limit, start, orderBy } = buildPagination(query);
    const where = {
      type: "delete",
    };

    if (query.status) {
      where.status = String(query.status).trim().toLowerCase();
    }

    if (!scope.isSuperAdmin) {
      where.zone = scope.zone;
    }

    if (query.search) {
      const search = String(query.search).trim();
      if (search) {
        where.$or = [
          { reason: { $containsi: search } },
          { customReason: { $containsi: search } },
          { logement: { title: { $containsi: search } } },
          { logement: { city: { $containsi: search } } },
        ];
      }
    }

    const total = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).count({ where });
    const data = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: {
        logement: {
          fields: ["id", "title", "city", "zone"],
          populate: {
            owner: {
              fields: ["id", "agencyName"],
              populate: {
                user: {
                  fields: ["id", "username", "email"],
                },
              },
            },
          },
        },
        owner: {
          fields: ["id", "agencyName"],
          populate: {
            user: {
              fields: ["id", "username", "email"],
            },
          },
        },
        processedBy: {
          fields: ["id", "username", "email"],
        },
      },
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async approveLogementDeleteRequest(requestId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const deleteRequest = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findOne({
      where: { id: Number(requestId), type: "delete" },
      populate: {
        logement: {
          fields: ["id", "title", "zone", "city"],
          populate: {
            owner: {
              fields: ["id"],
              populate: {
                user: {
                  fields: ["id"],
                },
              },
            },
          },
        },
      },
    });

    if (!deleteRequest) {
      throw new Error("Demande de suppression introuvable");
    }
    if (deleteRequest.status !== "pending") {
      throw new Error("Cette demande n'est plus en attente");
    }

    const targetZone = normalizeZone(deleteRequest.zone || deleteRequest.logement?.zone);
    ensureZoneAllowed(scope, targetZone);

    const logementId = Number(deleteRequest.logement?.id || deleteRequest.logement || 0);
    if (logementId > 0) {
      const existingLogement = await strapi.db.query(LOGEMENT_ENTITY).findOne({
        where: { id: logementId },
        select: ["id"],
      });
      if (existingLogement) {
        await strapi.entityService.delete(LOGEMENT_ENTITY, logementId);
      }
    }

    const updatedRequest = await strapi.entityService.update(
      LOGEMENT_UPDATE_ENTITY,
      Number(requestId),
      {
        data: {
          status: "approved",
          processedBy: Number(options?.actorUser?.id),
          processedAt: new Date(),
          adminComment: "Suppression approuvee par l'administration",
        },
      }
    );

    const ownerUserId = Number(
      deleteRequest?.logement?.owner?.user?.id ||
        deleteRequest?.owner?.user?.id ||
        0
    );
    if (ownerUserId > 0) {
      await strapi.entityService.create(NOTIFICATION_ENTITY, {
        data: {
          user: ownerUserId,
          title: "Suppression approuvee",
          message:
            "Votre demande de suppression a ete approuvee. Le logement a ete supprime.",
          type: "system",
          priority: "high",
          dataRefId: Number(requestId),
          dataRefType: "logement_delete_request",
          isRead: false,
        },
      });
    }

    return updatedRequest;
  },

  async rejectLogementDeleteRequest(requestId, reason, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const adminReason = String(reason || "").trim();
    if (!adminReason) {
      throw new Error("Le motif de refus est obligatoire");
    }

    const deleteRequest = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findOne({
      where: { id: Number(requestId), type: "delete" },
      populate: {
        logement: {
          fields: ["id", "title", "zone"],
          populate: {
            owner: {
              fields: ["id"],
              populate: {
                user: {
                  fields: ["id"],
                },
              },
            },
          },
        },
        owner: {
          fields: ["id"],
          populate: {
            user: {
              fields: ["id"],
            },
          },
        },
      },
    });

    if (!deleteRequest) {
      throw new Error("Demande de suppression introuvable");
    }
    if (deleteRequest.status !== "pending") {
      throw new Error("Cette demande n'est plus en attente");
    }

    const targetZone = normalizeZone(deleteRequest.zone || deleteRequest.logement?.zone);
    ensureZoneAllowed(scope, targetZone);

    const updatedRequest = await strapi.entityService.update(
      LOGEMENT_UPDATE_ENTITY,
      Number(requestId),
      {
        data: {
          status: "rejected",
          processedBy: Number(options?.actorUser?.id),
          processedAt: new Date(),
          adminComment: adminReason,
        },
      }
    );

    const ownerUserId = Number(
      deleteRequest?.logement?.owner?.user?.id ||
        deleteRequest?.owner?.user?.id ||
        0
    );
    if (ownerUserId > 0) {
      await strapi.entityService.create(NOTIFICATION_ENTITY, {
        data: {
          user: ownerUserId,
          title: "Suppression refusee",
          message: `Votre demande de suppression a ete refusee. Motif: ${adminReason}`,
          type: "system",
          priority: "high",
          dataRefId: Number(requestId),
          dataRefType: "logement_delete_request",
          isRead: false,
        },
      });
    }

    return updatedRequest;
  },

  async getLogementUpdateRequests(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const { limit, start, orderBy } = buildPagination(query);
    const where = {
      type: "update",
    };

    if (query.status) {
      where.status = String(query.status).trim().toLowerCase();
    }

    if (!scope.isSuperAdmin) {
      where.zone = scope.zone;
    }

    if (query.search) {
      const search = String(query.search).trim();
      if (search) {
        where.$or = [
          { logement: { title: { $containsi: search } } },
          { logement: { city: { $containsi: search } } },
          { changes: { title: { $containsi: search } } },
          { changes: { city: { $containsi: search } } },
        ];
      }
    }

    const total = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).count({ where });
    const data = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: {
        logement: {
          fields: ["id", "title", "city", "price", "details", "description", "zone"],
          populate: {
            images: {
              fields: ["id", "url"],
            },
            owner: {
              fields: ["id", "agencyName"],
              populate: {
                user: {
                  fields: ["id", "username", "email"],
                },
              },
            },
          },
        },
        owner: {
          fields: ["id", "agencyName"],
          populate: {
            user: {
              fields: ["id", "username", "email"],
            },
          },
        },
        newImage: {
          fields: ["id", "url"],
        },
        processedBy: {
          fields: ["id", "username", "email"],
        },
      },
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async approveLogementUpdateRequest(requestId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const updateRequest = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findOne({
      where: { id: Number(requestId), type: "update" },
      populate: {
        logement: {
          fields: ["id", "title", "zone", "city", "location", "wilaya"],
          populate: {
            owner: {
              fields: ["id"],
              populate: {
                user: {
                  fields: ["id"],
                },
              },
            },
            images: {
              fields: ["id", "url"],
            },
          },
        },
        owner: {
          fields: ["id"],
          populate: {
            user: {
              fields: ["id"],
            },
          },
        },
        newImage: {
          fields: ["id", "url"],
        },
      },
    });

    if (!updateRequest) {
      throw new Error("Demande de modification introuvable");
    }
    if (updateRequest.status !== "pending") {
      throw new Error("Cette demande n'est plus en attente");
    }

    const targetZone = normalizeZone(updateRequest.zone || updateRequest.logement?.zone);
    ensureZoneAllowed(scope, targetZone);

    const logementId = Number(updateRequest.logement?.id || updateRequest.logement || 0);
    if (logementId <= 0) {
      throw new Error("Logement cible introuvable");
    }

    const rawChanges =
      updateRequest.changes && typeof updateRequest.changes === "object"
        ? updateRequest.changes
        : {};
    const allowedFields = ["title", "city", "location", "price", "details", "description"];
    const updateData = {};
    for (const field of allowedFields) {
      if (!Object.prototype.hasOwnProperty.call(rawChanges, field)) continue;
      updateData[field] = rawChanges[field];
    }

    const imageIdsFromChanges = Array.isArray(rawChanges.newImageIds)
      ? rawChanges.newImageIds
          .map((value) => Number(value))
          .filter((value) => !Number.isNaN(value) && value > 0)
      : [];

    if (imageIdsFromChanges.length) {
      updateData.images = imageIdsFromChanges;
    } else if (updateRequest.newImage?.id) {
      updateData.images = [Number(updateRequest.newImage.id)];
    } else if (Array.isArray(updateRequest.newImage)) {
      const requestMediaIds = updateRequest.newImage
        .map((item) => Number(item?.id || 0))
        .filter((id) => id > 0);
      if (requestMediaIds.length) {
        updateData.images = requestMediaIds;
      }
    }

    const existing = await strapi.db.query(LOGEMENT_ENTITY).findOne({
      where: { id: logementId },
      select: ["id", "city", "location", "wilaya", "zone"],
    });
    if (!existing) {
      throw new Error("Logement introuvable");
    }

    const zoneData = computeZoneAndWilaya(updateData, existing);
    if (zoneData.wilaya) updateData.wilaya = zoneData.wilaya;
    if (zoneData.zone) updateData.zone = zoneData.zone;

    updateData.moderationStatus = "approved";
    updateData.adminComment = null;

    await strapi.entityService.update(LOGEMENT_ENTITY, logementId, {
      data: updateData,
    });

    const updatedRequest = await strapi.entityService.update(
      LOGEMENT_UPDATE_ENTITY,
      Number(requestId),
      {
        data: {
          status: "approved",
          processedBy: Number(options?.actorUser?.id),
          processedAt: new Date(),
          adminComment: "Modification approuvee par l'administration",
        },
      }
    );

    const ownerUserId = Number(
      updateRequest?.logement?.owner?.user?.id ||
        updateRequest?.owner?.user?.id ||
        0
    );
    if (ownerUserId > 0) {
      await strapi.entityService.create(NOTIFICATION_ENTITY, {
        data: {
          user: ownerUserId,
          title: "Modification approuvee",
          message:
            "Votre demande de modification a ete approuvee et publiee.",
          type: "system",
          priority: "high",
          dataRefId: Number(requestId),
          dataRefType: "logement_update_request",
          isRead: false,
        },
      });
    }

    return updatedRequest;
  },

  async rejectLogementUpdateRequest(requestId, reason, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const adminReason = String(reason || "").trim();
    if (!adminReason) {
      throw new Error("Le motif de refus est obligatoire");
    }

    const updateRequest = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findOne({
      where: { id: Number(requestId), type: "update" },
      populate: {
        logement: {
          fields: ["id", "title", "zone"],
          populate: {
            owner: {
              fields: ["id"],
              populate: {
                user: {
                  fields: ["id"],
                },
              },
            },
          },
        },
        owner: {
          fields: ["id"],
          populate: {
            user: {
              fields: ["id"],
            },
          },
        },
      },
    });

    if (!updateRequest) {
      throw new Error("Demande de modification introuvable");
    }
    if (updateRequest.status !== "pending") {
      throw new Error("Cette demande n'est plus en attente");
    }

    const targetZone = normalizeZone(updateRequest.zone || updateRequest.logement?.zone);
    ensureZoneAllowed(scope, targetZone);

    const updatedRequest = await strapi.entityService.update(
      LOGEMENT_UPDATE_ENTITY,
      Number(requestId),
      {
        data: {
          status: "rejected",
          processedBy: Number(options?.actorUser?.id),
          processedAt: new Date(),
          adminComment: adminReason,
        },
      }
    );

    const ownerUserId = Number(
      updateRequest?.logement?.owner?.user?.id ||
        updateRequest?.owner?.user?.id ||
        0
    );
    if (ownerUserId > 0) {
      await strapi.entityService.create(NOTIFICATION_ENTITY, {
        data: {
          user: ownerUserId,
          title: "Modification refusee",
          message: `Votre demande de modification a ete refusee. Motif: ${adminReason}`,
          type: "system",
          priority: "high",
          dataRefId: Number(requestId),
          dataRefType: "logement_update_request",
          isRead: false,
        },
      });
    }

    return updatedRequest;
  },

  async validateLogement(logementId, approved, reason, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);

    const normalizedReason = typeof reason === "string" ? reason.trim() : "";
    if (!approved && !normalizedReason) {
      throw new Error("Le motif de refus est obligatoire");
    }

    const publication = await strapi.db.query(PUBLICATION_ENTITY).findOne({
      where: { id: Number(logementId) },
      populate: ["owner.user", "images"],
    });

    if (!publication) {
      throw new Error("Demande de publication introuvable");
    }
    const publicationZone =
      computeZoneAndWilaya(publication, publication).zone ||
      normalizeZone(publication.zone);
    ensureZoneAllowed(scope, publicationZone);

    let createdLogement = null;

    if (approved) {
      const zoneData = computeZoneAndWilaya(publication, publication);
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
          wilaya: zoneData.wilaya,
          zone: zoneData.zone,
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
          publicationPaymentStatus: "pending",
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
        ? "Votre logement a été validé par l'administration. Il sera visible dans l'accueil après paiement des frais de publication."
        : `Votre demande de publication a été refusée par l'administration. Raison: ${normalizedReason}`,
      type: approved ? "LOGEMENT_APPROVED" : "LOGEMENT_REJECTED",
      priority: "high",
      dataRefId: refId,
      dataRefType: refType,
    };

    if (ownerUserId) {
      notificationPayload.user = Number(ownerUserId);
    }

    await strapi.entityService.create(NOTIFICATION_ENTITY, { data: notificationPayload });

    if (approved && createdLogement?.id) {
      try {
        await paymentService.createListingPaymentForLogement(createdLogement.id);
      } catch (paymentError) {
        strapi.log.error(
          "Erreur création paiement publication logement",
          paymentError
        );
      }
    }

    const ownerEmail = String(publication?.owner?.user?.email || "").trim().toLowerCase();
    if (ownerEmail) {
      try {
        await sendSmartStayEmail({
          to: ownerEmail,
          subject: approved
            ? "Publication logement acceptée - SmartStay"
            : "Publication logement refusée - SmartStay",
          preheader: approved
            ? "Votre publication a été acceptée, paiement requis"
            : "Votre publication a été refusée",
          badge: "Modération publication",
          title: approved ? "Publication acceptée" : "Publication refusée",
          greeting: `Bonjour ${publication?.owner?.user?.username || "propriétaire"},`,
          intro: approved
            ? "Votre demande de publication logement a été acceptée par l'administration. Le paiement des frais de publication est requis pour l'afficher dans l'accueil."
            : "Votre demande de publication logement a été refusée par l'administration.",
          highlights: approved
            ? [
                `Logement: ${publication?.title || "Sans titre"}`,
                "Statut visibilité: en attente de paiement",
              ]
            : [
                `Logement: ${publication?.title || "Sans titre"}`,
                `Motif: ${normalizedReason}`,
              ],
          note: approved
            ? "Ouvrez l'espace Paiements logements pour payer ou refuser les frais de publication."
            : "Vous pouvez corriger la publication puis soumettre une nouvelle demande.",
          footer: "SmartStay • Validation des publications",
        });
      } catch (emailError) {
        strapi.log.error("Erreur email validation publication owner", emailError);
      }
    }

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

  async getColocationRequests(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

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

  async deleteColocationRequest(requestId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

    const request = await strapi.db.query(COLOCATION_ENTITY).findOne({ where: { id: Number(requestId) } });

    if (!request) {
      throw new Error("Demande de colocation introuvable");
    }

    return await strapi.entityService.delete(COLOCATION_ENTITY, Number(requestId));
  },

  async getConversations(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const { limit, start } = buildPagination(query);
    const messageLimit = Math.min(
      Math.max(Number(query.messagesLimit || query.messages_limit || 120) || 120, 1),
      500
    );
    const where = {};
    const requestedSource = String(query.type || query.source || "all")
      .trim()
      .toLowerCase();
    const includeClassic = !["agent_ia", "roommate"].includes(requestedSource);
    const includeAgentIA = !["classic", "roommate"].includes(requestedSource);
    const includeRoommate = !["classic", "agent_ia"].includes(requestedSource);

    if (query.student) where.student = Number(query.student);
    if (query.owner) where.owner = Number(query.owner);
    if (query.logement) where.logement = Number(query.logement);
    let canLoadClassic = includeClassic;
    if (!scope.isSuperAdmin) {
      const scopedLogementIds = await listScopedLogementIds(scope);
      if (!scopedLogementIds.length) {
        canLoadClassic = false;
      } else {
        where.logement = query.logement
          ? { $in: scopedLogementIds.filter((id) => id === Number(query.logement)) }
          : { $in: scopedLogementIds };
        if (query.logement && !where.logement.$in.length) {
          canLoadClassic = false;
        }
      }
    }

    const conversations = canLoadClassic
      ? await strapi.db.query(CONVERSATION_ENTITY).findMany({
          where,
          orderBy: { lastMessageAt: "desc" },
          populate: ["student", "owner", "logement", "participants"],
        })
      : [];
    const enriched = [];
    for (const conversation of conversations) {
      const item = await enrichAdminConversationWithMessages(conversation, messageLimit);
      enriched.push({
        ...item,
        conversationType: "classic",
        source: "classic",
      });
    }

    if (includeAgentIA && !query.student && !query.owner && !query.logement) {
      const agentIAConversations = await buildAgentIAConversations(query, messageLimit);
      enriched.push(...agentIAConversations);
    }

    if (includeRoommate && !query.owner && !query.logement) {
      const roommateConversations = await buildRoommateConversations(
        query,
        messageLimit,
        scope
      );
      enriched.push(...roommateConversations);
    }

    enriched.sort((a, b) => {
      const aTime = new Date(a.lastMessageAt || a.updatedAt || a.createdAt || 0).getTime();
      const bTime = new Date(b.lastMessageAt || b.updatedAt || b.createdAt || 0).getTime();
      return bTime - aTime;
    });

    const total = enriched.length;
    const data = enriched.slice(start, start + limit);

    return { data, meta: buildMeta(total, start, limit) };
  },

  async deleteMessage(messageId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureAdminAccountIsActive(scope);

    const message = await strapi.db.query(MESSAGE_ENTITY).findOne({
      where: { id: Number(messageId) },
      populate: {
        conversation: {
          populate: ["logement"],
        },
      },
    });

    if (!message) {
      throw new Error("Message introuvable");
    }
    if (!scope.isSuperAdmin) {
      const conversationLogement = message.conversation?.logement || null;
      const conversationZone =
        normalizeZone(conversationLogement?.zone) ||
        deriveZoneFromGeo({
          wilaya: conversationLogement?.wilaya,
          city: conversationLogement?.city,
          location: conversationLogement?.location,
        });
      ensureZoneAllowed(scope, conversationZone);
    }

    return await strapi.entityService.delete(MESSAGE_ENTITY, Number(messageId));
  },

  async getReviews(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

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

  async deleteReview(reviewId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

    const review = await strapi.db.query(REVIEW_ENTITY).findOne({ where: { id: Number(reviewId) } });

    if (!review) {
      throw new Error("Avis introuvable");
    }

    return await strapi.entityService.delete(REVIEW_ENTITY, Number(reviewId));
  },

  async getReports(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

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

  async resolveReport(reportId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

    const report = await strapi.db.query(REPORT_ENTITY).findOne({ where: { id: Number(reportId) } });

    if (!report) {
      throw new Error("Signalement introuvable");
    }

    return await strapi.entityService.update(REPORT_ENTITY, Number(reportId), {
      data: { status: "resolved" },
    });
  },

  async closeReport(reportId, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

    const report = await strapi.db.query(REPORT_ENTITY).findOne({ where: { id: Number(reportId) } });

    if (!report) {
      throw new Error("Signalement introuvable");
    }

    return await strapi.entityService.update(REPORT_ENTITY, Number(reportId), {
      data: { status: "rejected" },
    });
  },

  async getAgentIAInteractions(query = {}, options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

    const { limit, start, orderBy } = buildPagination(query);
    const where = {};

    if (query.user) where.user = Number(query.user);
    if (query.role) where.role = query.role;
    if (query.intent) where.intent = { $containsi: String(query.intent) };
    if (query.sessionId) where.sessionId = String(query.sessionId);
    if (query.interactionId) where.interactionId = String(query.interactionId);

    const total = await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).count({ where });
    const data = await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).findMany({
      where,
      orderBy,
      limit,
      offset: start,
      populate: ["user"],
    });

    return { data, meta: buildMeta(total, start, limit) };
  },

  async getSettings(options = {}) {
    const scope = getScopeOrThrow(options.actorUser);
    ensureSuperAdmin(scope);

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
