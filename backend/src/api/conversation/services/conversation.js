"use strict";

const notificationService = require("../../notification/services/notification");
const firebaseAdmin = require("../../../firebase/admin");

const CONVERSATION_ENTITY = "api::conversation.conversation";
const MESSAGE_ENTITY = "api::message.message";
const CONTACT_PENDING = "pending";
const CONTACT_ACCEPTED = "accepted";
const CONTACT_REJECTED = "rejected";
const APPROVED_LOGEMENT_STATUSES = ["approved", "APPROVED"];
const MESSAGE_DELETE_WINDOW_MS = 10 * 60 * 1000;
const PRESENCE_ONLINE_TTL_MS = 90 * 1000;
const PRESENCE_TABLE = "user_presence";

const CONVERSATION_POPULATE = {
  logement: {
    populate: {
      images: true,
      owner: {
        populate: ["user"],
      },
    },
  },
  student: true,
  owner: true,
  participants: true,
  archivedBy: true,
  deletedBy: true,
  contactRequestedBy: true,
  blockedBy: true,
  blockedUser: true,
};

const MESSAGE_POPULATE = {
  sender: true,
  attachment: true,
  repliedTo: true,
  conversation: {
    populate: CONVERSATION_POPULATE,
  },
};

const getOwnerProfileByUserId = async (userId) => {
  return await strapi.db.query("api::owner.owner").findOne({
    where: { user: Number(userId) },
    populate: ["user", "main_image"],
  });
};

const isPublicLogement = (logement) =>
  APPROVED_LOGEMENT_STATUSES.includes(logement?.moderationStatus) &&
  logement?.publicationPaymentStatus === "paid";

const getStudentProfileByUserId = async (userId) => {
  return await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { user: Number(userId) },
    populate: ["user", "photo"],
  });
};

const getStudentProfileByProfileId = async (studentId) => {
  return await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { id: Number(studentId) },
    populate: ["user"],
  });
};

const normalizeUserId = (id) => Number(id);

const userInConversation = (conversation, userId) => {
  const participantIds = new Set();

  if (conversation.student) {
    participantIds.add(conversation.student.id || conversation.student);
  }

  if (conversation.owner) {
    participantIds.add(conversation.owner.id || conversation.owner);
  }

  if (Array.isArray(conversation.participants)) {
    conversation.participants.forEach((user) => participantIds.add(user.id));
  }

  return participantIds.has(userId);
};

const isArchivedByUser = (conversation, userId) => {
  return (
    Array.isArray(conversation.archivedBy) &&
    conversation.archivedBy.some((user) => user.id === userId)
  );
};

const isDeletedByUser = (conversation, userId) => {
  return (
    Array.isArray(conversation.deletedBy) &&
    conversation.deletedBy.some((user) => user.id === userId)
  );
};

const buildParticipantKey = (participantIds, logementId = null) => {
  const uniqueIds = Array.from(
    new Set(participantIds.map(normalizeUserId).filter(Boolean))
  ).sort((a, b) => a - b);

  const parts = uniqueIds.map(String);

  if (logementId) {
    parts.unshift(`L${Number(logementId)}`);
  }

  return parts.join(":");
};

const getConversation = async (conversationId) => {
  const conversation = await strapi.db.query(CONVERSATION_ENTITY).findOne({
    where: { id: Number(conversationId) },
    populate: CONVERSATION_POPULATE,
  });

  if (!conversation) {
    throw new Error("Conversation introuvable");
  }

  return conversation;
};

const toRelationId = (value) => Number(value?.id || value || 0) || null;

const relationIds = (values) => {
  if (!Array.isArray(values)) return [];
  return values.map(toRelationId).filter(Boolean);
};

const toIsoDate = (value) => {
  if (!value) return null;
  const date = value instanceof Date ? value : new Date(value);
  return Number.isNaN(date.getTime()) ? String(value) : date.toISOString();
};

const toNullableNumber = (value) => {
  const number = Number(value);
  return Number.isFinite(number) ? number : null;
};

const firestoreNow = () => firebaseAdmin.admin.firestore.FieldValue.serverTimestamp();

const compactUserForFirestore = (user) => {
  if (!user) return null;
  return {
    id: toRelationId(user),
    username: user.username || null,
    email: user.email || null,
    role: user.user_role || user.role || null,
  };
};

const compactLogementForFirestore = (logement) => {
  if (!logement) return null;
  const latitude = toNullableNumber(logement.latitude);
  const longitude = toNullableNumber(logement.longitude);
  const images = Array.isArray(logement.images)
    ? logement.images
        .map((image) => image?.url || null)
        .filter(Boolean)
    : [];

  return {
    id: toRelationId(logement),
    title: logement.title || logement.titre || logement.name || null,
    price: toNullableNumber(logement.price),
    location: logement.location || null,
    address: logement.address || null,
    city: logement.city || null,
    wilaya: logement.wilaya || null,
    zone: logement.zone || null,
    latitude,
    longitude,
    coordinates:
      latitude !== null && longitude !== null
        ? { latitude, longitude }
        : null,
    details: logement.details || null,
    rooms: toNullableNumber(logement.rooms),
    campusDistanceKm: toNullableNumber(logement.campusDistanceKm),
    availableNow: logement.availableNow === true,
    images,
  };
};

const buildFirestoreConversationPayload = (conversation) => ({
  id: Number(conversation.id),
  strapiId: String(conversation.id),
  logementId: toRelationId(conversation.logement),
  logementTitle:
    conversation.logement?.title ||
    conversation.logement?.titre ||
    conversation.logement?.name ||
    null,
  logement: compactLogementForFirestore(conversation.logement),
  studentUserId: toRelationId(conversation.student),
  student: compactUserForFirestore(conversation.student),
  ownerUserId: toRelationId(conversation.owner),
  owner: compactUserForFirestore(conversation.owner),
  participantIds: normalizeParticipants(conversation)
    .map((id) => Number(id))
    .filter((id) => Number.isFinite(id) && id > 0),
  participants: Array.isArray(conversation.participants)
    ? conversation.participants.map(compactUserForFirestore).filter(Boolean)
    : [],
  participantKeys: conversation.participantKeys || null,
  contactStatus: conversation.contactStatus || null,
  contactRequestedByUserId: toRelationId(conversation.contactRequestedBy),
  contactRequestMessage: conversation.contactRequestMessage || null,
  contactResponseMessage: conversation.contactResponseMessage || null,
  contactRespondedAt: toIsoDate(conversation.contactRespondedAt),
  lastMessage: conversation.lastMessage || null,
  lastMessageAt: toIsoDate(conversation.lastMessageAt),
  archivedByUserIds: relationIds(conversation.archivedBy),
  deletedByUserIds: relationIds(conversation.deletedBy),
  blockedByUserId: toRelationId(conversation.blockedBy),
  blockedUserId: toRelationId(conversation.blockedUser),
  blockedAt: toIsoDate(conversation.blockedAt),
  strapiCreatedAt: toIsoDate(conversation.createdAt),
  strapiUpdatedAt: toIsoDate(conversation.updatedAt),
  syncedAt: firestoreNow(),
});

const buildFirestoreMessagePayload = (message) => {
  const attachment = message.attachment || null;
  const sender = message.sender || null;

  return {
    id: Number(message.id),
    strapiId: String(message.id),
    conversationId: toRelationId(message.conversation),
    senderId: toRelationId(sender),
    senderName: sender?.username || sender?.email || null,
    text: message.text || null,
    messageType: message.messageType || (attachment ? "file" : "text"),
    attachmentId: toRelationId(attachment),
    attachmentName: attachment?.name || null,
    attachmentUrl: attachment?.url || null,
    attachmentMimeType: attachment?.mime || attachment?.mimeType || null,
    locationLat: toNullableNumber(message.locationLat),
    locationLng: toNullableNumber(message.locationLng),
    locationLabel: message.locationLabel || null,
    isRead: message.isRead === true,
    strapiCreatedAt: toIsoDate(message.createdAt),
    strapiUpdatedAt: toIsoDate(message.updatedAt),
    syncedAt: firestoreNow(),
  };
};

const syncConversationToFirestore = async (conversationOrId) => {
  try {
    const conversation =
      typeof conversationOrId === "object"
        ? conversationOrId
        : await getConversation(conversationOrId);

    if (!conversation?.id) return;
    await firebaseAdmin.writeConversation(
      conversation.id,
      buildFirestoreConversationPayload(conversation)
    );
  } catch (error) {
    strapi.log?.warn?.("Conversation Firestore non synchronisée", error);
  }
};

const syncMessageToFirestore = async (message) => {
  try {
    const conversationId = toRelationId(message?.conversation);
    if (!message?.id || !conversationId) return;
    await firebaseAdmin.writeConversationMessage(
      conversationId,
      message.id,
      buildFirestoreMessagePayload(message)
    );
  } catch (error) {
    strapi.log?.warn?.("Message Firestore non synchronisé", error);
  }
};

const deleteMessageFromFirestore = async (conversationId, messageId) => {
  try {
    await firebaseAdmin.deleteConversationMessage(conversationId, messageId);
  } catch (error) {
    strapi.log?.warn?.("Message Firestore non supprimé", error);
  }
};

const syncMessageReadStateToFirestore = async (conversationId, messageId, isRead) => {
  try {
    await firebaseAdmin.writeConversationMessage(conversationId, messageId, {
      isRead: isRead === true,
      strapiUpdatedAt: new Date().toISOString(),
      syncedAt: firestoreNow(),
    });
  } catch (error) {
    strapi.log?.warn?.("État de lecture Firestore non synchronisé", error);
  }
};

const normalizeResyncBatchSize = (value, fallback = 100) => {
  const number = Number(value);
  if (!Number.isFinite(number)) return fallback;
  return Math.min(Math.max(Math.trunc(number), 1), 500);
};

const resyncClassicConversationsToFirestore = async (options = {}) => {
  const batchSize = normalizeResyncBatchSize(options.batchSize);
  const dryRun = options.dryRun === true;
  const logger = options.logger || strapi.log || console;
  const stats = {
    dryRun,
    conversations: { total: 0, synced: 0, failed: 0 },
    messages: { total: 0, synced: 0, failed: 0, skipped: 0 },
  };

  const conversationTotal = await strapi.db.query(CONVERSATION_ENTITY).count();
  for (let start = 0; start < conversationTotal; start += batchSize) {
    const conversations = await strapi.db.query(CONVERSATION_ENTITY).findMany({
      populate: CONVERSATION_POPULATE,
      orderBy: { id: "asc" },
      start,
      limit: batchSize,
    });

    for (const conversation of conversations) {
      stats.conversations.total += 1;
      if (dryRun) {
        stats.conversations.synced += 1;
        continue;
      }

      try {
        await firebaseAdmin.writeConversation(
          conversation.id,
          buildFirestoreConversationPayload(conversation)
        );
        stats.conversations.synced += 1;
      } catch (error) {
        stats.conversations.failed += 1;
        logger?.warn?.(
          `[FIRESTORE_RESYNC] conversation ${conversation.id} non synchronisee`,
          error
        );
      }
    }

    logger?.info?.(
      `[FIRESTORE_RESYNC] conversations ${Math.min(
        start + conversations.length,
        conversationTotal
      )}/${conversationTotal}`
    );
  }

  const messageTotal = await strapi.db.query(MESSAGE_ENTITY).count();
  for (let start = 0; start < messageTotal; start += batchSize) {
    const messages = await strapi.db.query(MESSAGE_ENTITY).findMany({
      populate: MESSAGE_POPULATE,
      orderBy: { id: "asc" },
      start,
      limit: batchSize,
    });

    for (const message of messages) {
      stats.messages.total += 1;
      const conversationId = toRelationId(message.conversation);
      if (!conversationId) {
        stats.messages.skipped += 1;
        continue;
      }

      if (dryRun) {
        stats.messages.synced += 1;
        continue;
      }

      try {
        await firebaseAdmin.writeConversationMessage(
          conversationId,
          message.id,
          buildFirestoreMessagePayload(message)
        );
        stats.messages.synced += 1;
      } catch (error) {
        stats.messages.failed += 1;
        logger?.warn?.(
          `[FIRESTORE_RESYNC] message ${message.id} non synchronise`,
          error
        );
      }
    }

    logger?.info?.(
      `[FIRESTORE_RESYNC] messages ${Math.min(
        start + messages.length,
        messageTotal
      )}/${messageTotal}`
    );
  }

  return stats;
};

const ensureConversationAccess = async (user, conversationId) => {
  const conversation = await getConversation(conversationId);
  const userId = Number(user.id);

  if (!userInConversation(conversation, userId)) {
    throw new Error("Accès refusé à cette conversation");
  }

  if (isDeletedByUser(conversation, userId)) {
    throw new Error("Conversation introuvable");
  }

  return conversation;
};

const ensureOwnerCanRespond = (conversation, userId) => {
  const ownerUserId = conversation.owner?.id || conversation.owner;
  if (Number(ownerUserId) !== Number(userId)) {
    throw new Error("Seul le propriétaire peut répondre à cette demande");
  }

  if (conversation.contactStatus !== CONTACT_PENDING) {
    throw new Error("Cette demande a déjà été traitée");
  }
};

const getBlockState = (conversation) => {
  const blockedBy = Number(conversation?.blockedBy?.id || conversation?.blockedBy || 0);
  const blockedUser = Number(conversation?.blockedUser?.id || conversation?.blockedUser || 0);
  return {
    isBlocked: blockedBy > 0 && blockedUser > 0,
    blockedBy,
    blockedUser,
  };
};

const normalizeParticipants = (conversation) => {
  const participants = new Set();

  if (conversation.student) {
    participants.add(conversation.student.id || conversation.student);
  }

  if (conversation.owner) {
    participants.add(conversation.owner.id || conversation.owner);
  }

  if (Array.isArray(conversation.participants)) {
    conversation.participants.forEach((user) => participants.add(user.id));
  }

  return Array.from(participants).filter(Boolean);
};

const getPresenceRowsByUserIds = async (userIds) => {
  const ids = Array.from(
    new Set(userIds.map((id) => Number(id)).filter((id) => id > 0))
  );

  if (ids.length === 0) {
    return {};
  }

  const rows = await strapi.db.connection(PRESENCE_TABLE).whereIn("user_id", ids);

  return rows.reduce((map, row) => {
    map[Number(row.user_id)] = row;
    return map;
  }, {});
};

const LOCATION_PREFIX = "Localisation partagée:";

const extractLocationFromText = (rawText) => {
  const text = String(rawText || "").trim();
  if (!text.toLowerCase().startsWith(LOCATION_PREFIX.toLowerCase())) {
    return null;
  }
  const urlText = text.split(":").slice(1).join(":").trim();
  try {
    const parsed = new URL(urlText);
    const q = parsed.searchParams.get("q") || "";
    const [latText, lngText] = q.split(",").map((v) => v.trim());
    const lat = Number(latText);
    const lng = Number(lngText);
    if (Number.isFinite(lat) && Number.isFinite(lng)) {
      return {
        label: "Localisation partagée",
        lat,
        lng,
      };
    }
  } catch (_) {}
  return { label: "Localisation partagée", lat: null, lng: null };
};

const inferAttachmentType = (file) => {
  const mime = String(file?.type || file?.mimetype || "").toLowerCase();
  if (mime.startsWith("image/")) return "image";
  if (mime.startsWith("audio/")) return "audio";
  return "file";
};

const createMessageRecord = async ({ conversationId, senderId, text, files = null }) => {
  const conversation = await strapi.db.query(CONVERSATION_ENTITY).findOne({
    where: { id: Number(conversationId) },
    populate: ["student", "owner"],
  });

  if (!conversation) {
    throw new Error("Conversation introuvable");
  }

  const locationData = extractLocationFromText(text);
  const messageTypeFromText = locationData ? "location" : "text";
  const fileInput =
    files?.attachment ||
    files?.file ||
    files?.["files.attachment"] ||
    files?.["files.file"] ||
    files?.files?.attachment ||
    files?.files?.file ||
    null;
  const firstFile = Array.isArray(fileInput) ? fileInput[0] : fileInput;
  const messageType = firstFile ? inferAttachmentType(firstFile) : messageTypeFromText;

  const message = await strapi.entityService.create(MESSAGE_ENTITY, {
    data: {
      conversation: Number(conversationId),
      sender: Number(senderId),
      text: text || null,
      messageType,
      locationLat: locationData?.lat ?? null,
      locationLng: locationData?.lng ?? null,
      locationLabel: locationData?.label ?? null,
      isRead: false,
    },
    populate: MESSAGE_POPULATE,
  });

  if (fileInput) {
    const fileArray = Array.isArray(fileInput) ? fileInput : [fileInput];

    await strapi.plugin("upload").service("upload").upload({
      data: {
        refId: message.id,
        ref: "api::message.message",
        field: "attachment",
      },
      files: [fileArray[0]],
    });
  }

  await strapi.db.query(CONVERSATION_ENTITY).update({
    where: { id: Number(conversationId) },
    data: {
      lastMessage:
        text ||
        (messageType === "image"
          ? "Photo"
          : messageType === "audio"
          ? "Message vocal"
          : messageType === "location"
          ? "Localisation partagée"
          : "Pièce jointe"),
      lastMessageAt: new Date().toISOString(),
    },
  });

  try {
    const sender = await strapi.db.query("plugin::users-permissions.user").findOne({
      where: { id: Number(senderId) },
      select: ["id", "username", "email"],
    });
    const senderName = sender?.username || sender?.email || "Utilisateur";

    const studentId = Number(conversation.student?.id || conversation.student || 0);
    const ownerId = Number(conversation.owner?.id || conversation.owner || 0);
    const recipientId = studentId === Number(senderId) ? ownerId : studentId;

    if (recipientId > 0 && recipientId !== Number(senderId)) {
      await notificationService.createNotification({
        userId: recipientId,
        title: "Nouveau message",
        message: `${senderName} vous a envoyé un message.`,
        type: "NEW_MESSAGE",
        priority: "medium",
        dataRefId: Number(conversationId),
        dataRefType: "conversation",
      });
    }
  } catch (error) {
    strapi.log.warn("Notification message non envoyée", error);
  }

  const savedMessage = await strapi.db.query(MESSAGE_ENTITY).findOne({
    where: { id: message.id },
    populate: MESSAGE_POPULATE,
  });

  await syncConversationToFirestore(conversationId);
  await syncMessageToFirestore(savedMessage);

  return savedMessage;
};

const formatConversation = async (conversation) => {
  const studentUserId = conversation.student?.id || conversation.student || null;
  const ownerUserId = conversation.owner?.id || conversation.owner || null;
  const studentProfile = studentUserId
    ? await getStudentProfileByUserId(studentUserId)
    : null;
  const ownerProfile = ownerUserId
    ? await getOwnerProfileByUserId(ownerUserId)
    : null;

  const studentDisplayName = [
    studentProfile?.prenom,
    studentProfile?.nom,
  ]
    .filter((value) => String(value || "").trim().isNotEmpty)
    .join(" ")
    .trim();
  const ownerDisplayName = String(ownerProfile?.agencyName || "").trim();

  const toDate = (value) => {
    if (!value) return null;
    const date = value instanceof Date ? value : new Date(value);
    return Number.isNaN(date.getTime()) ? null : date;
  };

  const presenceRows = await getPresenceRowsByUserIds([studentUserId, ownerUserId]);

  const resolveUserPresence = (user, presenceRow) => {
    if (!user) {
      return { isOnline: false, lastSeenAt: null, lastHeartbeatAt: null };
    }
    const isOnlineRaw =
      presenceRow?.is_online === true ||
      presenceRow?.is_online === 1 ||
      user.is_online === true ||
      user.isOnline === true;
    const lastHeartbeatAt =
      toDate(presenceRow?.last_activity) ||
      toDate(user.last_heartbeat_at || user.lastHeartbeatAt);
    const lastSeenAtRaw =
      toDate(presenceRow?.last_seen) ||
      toDate(user.last_seen_at || user.lastSeenAt);
    const lastLogoutAt = toDate(user.last_logout_at || user.lastLogoutAt);
    const lastActivityAt = lastHeartbeatAt;
    const candidates = [lastSeenAtRaw, lastLogoutAt, lastActivityAt].filter(
      (value) => value instanceof Date
    );
    const lastSeenAt = candidates.reduce(
      (best, current) =>
        !best || current.getTime() > best.getTime() ? current : best,
      null
    );
    const heartbeatFresh =
      lastHeartbeatAt && Date.now() - lastHeartbeatAt.getTime() <= PRESENCE_ONLINE_TTL_MS;
    return {
      isOnline: Boolean(isOnlineRaw && heartbeatFresh),
      lastSeenAt,
      lastHeartbeatAt,
    };
  };

  const studentPresence = resolveUserPresence(
    conversation.student,
    presenceRows[Number(studentUserId)]
  );
  const ownerPresence = resolveUserPresence(
    conversation.owner,
    presenceRows[Number(ownerUserId)]
  );

  return {
    ...conversation,
    studentUserId,
    ownerUserId,
    studentProfileId: studentProfile?.id || null,
    ownerProfileId: ownerProfile?.id || conversation.logement?.owner?.id || null,
    requestedByUserId:
      conversation.contactRequestedBy?.id || conversation.contactRequestedBy || null,
    studentDisplayName:
      studentDisplayName ||
      conversation.student?.username ||
      conversation.student?.email ||
      null,
    ownerDisplayName:
      ownerDisplayName ||
      conversation.owner?.username ||
      conversation.owner?.email ||
      null,
    studentAvatarUrl: studentProfile?.photo?.url || null,
    ownerAvatarUrl:
      ownerProfile?.main_image?.url ||
      conversation.logement?.owner?.main_image?.url ||
      null,
    studentIsOnline: studentPresence.isOnline,
    ownerIsOnline: ownerPresence.isOnline,
    studentLastSeenAt: studentPresence.lastSeenAt,
    ownerLastSeenAt: ownerPresence.lastSeenAt,
    studentLastHeartbeatAt: studentPresence.lastHeartbeatAt,
    ownerLastHeartbeatAt: ownerPresence.lastHeartbeatAt,
    isBlocked:
      Number(conversation?.blockedBy?.id || conversation?.blockedBy || 0) > 0 &&
      Number(conversation?.blockedUser?.id || conversation?.blockedUser || 0) > 0,
    blockedByUserId: Number(
      conversation?.blockedBy?.id || conversation?.blockedBy || 0
    ) || null,
    blockedUserId: Number(
      conversation?.blockedUser?.id || conversation?.blockedUser || 0
    ) || null,
    blockedAt: conversation?.blockedAt || null,
  };
};

module.exports = {
  async resyncFirestore(options = {}) {
    return await resyncClassicConversationsToFirestore(options);
  },

  async createConversation(user, data) {
    const userId = Number(user.id);
    const logementId = Number(data.logementId || data.logement || 0);
    const initialMessage = String(
      data.initialMessage || data.message || data.contactMessage || ""
    ).trim();

    const providedParticipantIds = Array.isArray(data.participantIds)
      ? data.participantIds.map(normalizeUserId).filter(Boolean)
      : [];

    const requestedUserIds = Array.isArray(data.participants)
      ? data.participants.map(normalizeUserId).filter(Boolean)
      : [];

    const participantIds = Array.from(
      new Set([userId, ...providedParticipantIds, ...requestedUserIds])
    );

    if (participantIds.length < 2 && !logementId) {
      throw new Error("Au moins deux participants sont nécessaires");
    }

    if (logementId) {
      const logement = await strapi.db.query("api::logement.logement").findOne({
        where: { id: logementId },
        populate: {
          owner: { populate: ["user"] },
        },
      });

      if (!logement) {
        throw new Error("Logement introuvable");
      }

      const studentProfile = await getStudentProfileByUserId(userId);
      const ownerProfile = await getOwnerProfileByUserId(userId);

      let studentUserId = null;
      let ownerUserId = null;
      let contactStatus = CONTACT_PENDING;
      let contactRequestedBy = userId;

      if (studentProfile) {
        if (!isPublicLogement(logement)) {
          throw new Error("Ce logement n'est pas disponible pour contact");
        }

        studentUserId = userId;
        ownerUserId = logement.owner?.user?.id;

        if (!ownerUserId) {
          throw new Error("Owner introuvable pour ce logement");
        }
      } else if (ownerProfile) {
        ownerUserId = ownerProfile.user?.id || userId;

        let resolvedStudentUserId = null;

        if (data.studentUserId) {
          resolvedStudentUserId = Number(data.studentUserId);
        } else if (data.studentId) {
          const studentProfileById = await getStudentProfileByProfileId(data.studentId);

          if (!studentProfileById?.user?.id) {
            throw new Error("Étudiant introuvable");
          }

          resolvedStudentUserId = Number(studentProfileById.user.id);
        }

        if (!resolvedStudentUserId) {
          throw new Error("studentId ou studentUserId requis pour le propriétaire");
        }

        studentUserId = resolvedStudentUserId;
        contactStatus = CONTACT_ACCEPTED;
      } else {
        throw new Error("Profil utilisateur invalide pour ce logement");
      }

      const existingConversation = await strapi.db.query(CONVERSATION_ENTITY).findOne({
        where: {
          logement: logementId,
          student: studentUserId,
          owner: ownerUserId,
        },
        populate: CONVERSATION_POPULATE,
      });

      if (existingConversation) {
        if (initialMessage) {
          await createMessageRecord({
            conversationId: existingConversation.id,
            senderId: userId,
            text: initialMessage,
          });

          if (existingConversation.contactStatus === CONTACT_PENDING) {
            await strapi.db.query(CONVERSATION_ENTITY).update({
              where: { id: Number(existingConversation.id) },
              data: {
                contactRequestMessage: initialMessage,
                lastMessageAt: new Date().toISOString(),
              },
            });
          }
        }

        await syncConversationToFirestore(existingConversation.id);
        return await formatConversation(await getConversation(existingConversation.id));
      }

      const participantKey = buildParticipantKey([studentUserId, ownerUserId], logementId);
      const createdConversation = await strapi.entityService.create(CONVERSATION_ENTITY, {
        data: {
          logement: logementId,
          student: studentUserId,
          owner: ownerUserId,
          participantKeys: participantKey,
          lastMessage: initialMessage || "Nouvelle demande de contact",
          lastMessageAt: new Date().toISOString(),
          contactStatus,
          contactRequestedBy,
          contactRequestMessage: initialMessage || null,
        },
        populate: CONVERSATION_POPULATE,
      });

      if (initialMessage) {
        await createMessageRecord({
          conversationId: createdConversation.id,
          senderId: userId,
          text: initialMessage,
        });
      }

      await syncConversationToFirestore(createdConversation.id);
      return await formatConversation(await getConversation(createdConversation.id));
    }

    const cleanParticipantIds = Array.from(new Set(participantIds));
    const participantKey = buildParticipantKey(cleanParticipantIds);

    const existingConversation = await strapi.db.query(CONVERSATION_ENTITY).findOne({
      where: {
        participantKeys: participantKey,
      },
      populate: CONVERSATION_POPULATE,
    });

    if (existingConversation) {
      await syncConversationToFirestore(existingConversation.id);
      return await formatConversation(existingConversation);
    }

    const conversation = await strapi.entityService.create(CONVERSATION_ENTITY, {
      data: {
        participantKeys: participantKey,
        participants: cleanParticipantIds.map((id) => ({ id })),
        lastMessage: null,
        lastMessageAt: new Date().toISOString(),
        contactStatus: CONTACT_ACCEPTED,
        contactRequestedBy: userId,
      },
      populate: CONVERSATION_POPULATE,
    });

    await syncConversationToFirestore(conversation.id);
    return await formatConversation(conversation);
  },

  async createOrGet(user, data) {
    if (!data?.logementId) {
      throw new Error("logementId requis");
    }
    return await this.createConversation(user, data);
  },

  async listConversations(user, query = {}) {
    const userId = Number(user.id);
    const page = Math.max(Number(query.page) || 1, 1);
    const pageSize = Math.min(Math.max(Number(query.pageSize) || 10, 1), 100);
    const start = (page - 1) * pageSize;
    const sortBy = ["lastMessageAt", "createdAt"].includes(query.sortBy)
      ? query.sortBy
      : "lastMessageAt";
    const sortOrder = query.sortOrder === "asc" ? "asc" : "desc";

    const where = {
      $or: [{ student: userId }, { owner: userId }, { participants: userId }],
    };

    if (query.logementId) {
      where.logement = Number(query.logementId);
    }

    let conversations = await strapi.db.query(CONVERSATION_ENTITY).findMany({
      where,
      populate: CONVERSATION_POPULATE,
      orderBy: { [sortBy]: sortOrder },
    });

    conversations = conversations.filter((conversation) => {
      if (!userInConversation(conversation, userId)) {
        return false;
      }

      if (isDeletedByUser(conversation, userId)) {
        return false;
      }

      if (query.status === "archived") {
        return isArchivedByUser(conversation, userId);
      }

      if (query.status === "active") {
        return !isArchivedByUser(conversation, userId);
      }

      if (query.contactStatus) {
        return conversation.contactStatus === query.contactStatus;
      }

      return true;
    });

    const total = conversations.length;
    const paginated = conversations.slice(start, start + pageSize);
    const formatted = [];
    for (const conversation of paginated) {
      formatted.push(await formatConversation(conversation));
    }

    return {
      data: formatted,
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

  async getConversationById(user, conversationId) {
    const conversation = await getConversation(conversationId);
    const userId = Number(user.id);

    if (!userInConversation(conversation, userId)) {
      throw new Error("Accès refusé à cette conversation");
    }

    if (isDeletedByUser(conversation, userId)) {
      throw new Error("Conversation introuvable");
    }

    return await formatConversation(conversation);
  },

  async getParticipants(user, conversationId) {
    const conversation = await this.getConversationById(user, conversationId);

    return {
      student: conversation.student,
      owner: conversation.owner,
      participants: conversation.participants,
      studentProfileId: conversation.studentProfileId,
      ownerProfileId: conversation.ownerProfileId,
    };
  },

  async addParticipant(user, conversationId, userIdToAdd) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const addUserId = normalizeUserId(userIdToAdd);

    if (!addUserId) {
      throw new Error("userId requis");
    }

    const existingIds = normalizeParticipants(conversation);

    if (existingIds.includes(addUserId)) {
      return await formatConversation(conversation);
    }

    const allParticipantIds = [...existingIds, addUserId];
    const participantKey = buildParticipantKey(
      allParticipantIds,
      conversation.logement?.id || conversation.logement
    );

    await strapi.entityService.update(CONVERSATION_ENTITY, conversation.id, {
      data: {
        participants: { connect: [{ id: addUserId }] },
        participantKeys: participantKey,
      },
    });

    return await formatConversation(await getConversation(conversationId));
  },

  async removeParticipant(user, conversationId, userIdToRemove) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const removeUserId = normalizeUserId(userIdToRemove);

    if (!removeUserId) {
      throw new Error("userId requis");
    }

    const studentId = conversation.student?.id || conversation.student;
    const ownerId = conversation.owner?.id || conversation.owner;

    if (removeUserId === studentId || removeUserId === ownerId) {
      throw new Error("Impossible de supprimer l'étudiant ou le propriétaire principal");
    }

    const participantIds = Array.isArray(conversation.participants)
      ? conversation.participants.map((user) => user.id)
      : [];

    if (!participantIds.includes(removeUserId)) {
      throw new Error("Participant introuvable");
    }

    const remainingIds = participantIds.filter((id) => id !== removeUserId);
    const allIds = [studentId, ownerId, ...remainingIds].filter(Boolean);
    const participantKey = buildParticipantKey(
      allIds,
      conversation.logement?.id || conversation.logement
    );

    await strapi.entityService.update(CONVERSATION_ENTITY, conversation.id, {
      data: {
        participants: { disconnect: [{ id: removeUserId }] },
        participantKeys: participantKey,
      },
    });

    return await formatConversation(await getConversation(conversationId));
  },

  async acceptRequest(user, conversationId, data = {}) {
    const conversation = await ensureConversationAccess(user, conversationId);
    ensureOwnerCanRespond(conversation, user.id);

    await strapi.entityService.update(CONVERSATION_ENTITY, conversation.id, {
      data: {
        contactStatus: CONTACT_ACCEPTED,
        contactResponseMessage: String(data.message || "").trim() || null,
        contactRespondedAt: new Date().toISOString(),
        lastMessage: "Demande de contact acceptée",
        lastMessageAt: new Date().toISOString(),
      },
    });

    await syncConversationToFirestore(conversationId);
    return await formatConversation(await getConversation(conversationId));
  },

  async rejectRequest(user, conversationId, data = {}) {
    const conversation = await ensureConversationAccess(user, conversationId);
    ensureOwnerCanRespond(conversation, user.id);

    await strapi.entityService.update(CONVERSATION_ENTITY, conversation.id, {
      data: {
        contactStatus: CONTACT_REJECTED,
        contactResponseMessage: String(data.message || "").trim() || null,
        contactRespondedAt: new Date().toISOString(),
        lastMessage: "Demande de contact refusée",
        lastMessageAt: new Date().toISOString(),
      },
    });

    await syncConversationToFirestore(conversationId);
    return await formatConversation(await getConversation(conversationId));
  },

  async archiveConversation(user, conversationId) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const userId = Number(user.id);

    if (isArchivedByUser(conversation, userId)) {
      return await formatConversation(conversation);
    }

    await strapi.entityService.update(CONVERSATION_ENTITY, conversation.id, {
      data: {
        archivedBy: { connect: [{ id: userId }] },
      },
    });

    await syncConversationToFirestore(conversationId);
    return await formatConversation(await getConversation(conversationId));
  },

  async unarchiveConversation(user, conversationId) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const userId = Number(user.id);

    if (!isArchivedByUser(conversation, userId)) {
      return await formatConversation(conversation);
    }

    await strapi.entityService.update(CONVERSATION_ENTITY, conversation.id, {
      data: {
        archivedBy: { disconnect: [{ id: userId }] },
      },
    });

    await syncConversationToFirestore(conversationId);
    return await formatConversation(await getConversation(conversationId));
  },

  async deleteConversation(user, conversationId) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const userId = Number(user.id);

    if (isDeletedByUser(conversation, userId)) {
      return await formatConversation(conversation);
    }

    await strapi.entityService.update(CONVERSATION_ENTITY, conversation.id, {
      data: {
        deletedBy: { connect: [{ id: userId }] },
      },
    });

    await syncConversationToFirestore(conversationId);
    return await formatConversation(await getConversation(conversationId));
  },

  async getMessages(user, conversationId, query = {}) {
    await ensureConversationAccess(user, conversationId);

    const where = {
      conversation: Number(conversationId),
    };

    if (query.text) {
      where.text = { $containsi: String(query.text) };
    }

    if (query.senderId) {
      where.sender = Number(query.senderId);
    }

    if (query.isRead !== undefined) {
      where.isRead = String(query.isRead) === "true";
    }

    const page = Math.max(Number(query.page) || 1, 1);
    const pageSize = Math.min(Math.max(Number(query.pageSize) || 20, 1), 100);
    const start = (page - 1) * pageSize;
    const sortBy = ["createdAt"].includes(query.sortBy) ? query.sortBy : "createdAt";
    const sortOrder = query.sortOrder === "asc" ? "asc" : "desc";

    const data = await strapi.db.query(MESSAGE_ENTITY).findMany({
      where,
      populate: MESSAGE_POPULATE,
      orderBy: { [sortBy]: sortOrder },
      start,
      limit: pageSize,
    });

    const total = await strapi.db.query(MESSAGE_ENTITY).count({ where });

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

  async sendMessage(user, conversationId, data, files = null) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const text = (data?.text || "").trim();

    if (!text && !files) {
      throw new Error("Message vide");
    }

    if (conversation.contactStatus !== CONTACT_ACCEPTED) {
      throw new Error("La demande de contact doit être acceptée avant de discuter");
    }

    const blockState = getBlockState(conversation);
    if (blockState.isBlocked) {
      throw new Error("Vous ne pouvez pas envoyer de message dans cette conversation");
    }

    return await createMessageRecord({
      conversationId,
      senderId: user.id,
      text,
      files,
    });
  },

  async blockConversation(user, conversationId) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const currentUserId = Number(user.id);
    const participantIds = normalizeParticipants(conversation).map(Number);
    const targetUserId = participantIds.find((id) => id !== currentUserId);

    if (!targetUserId) {
      throw new Error("Impossible de déterminer l'utilisateur à bloquer");
    }

    await strapi.entityService.update(CONVERSATION_ENTITY, Number(conversationId), {
      data: {
        blockedBy: currentUserId,
        blockedUser: targetUserId,
        blockedAt: new Date().toISOString(),
      },
    });

    await syncConversationToFirestore(conversationId);
    return await formatConversation(await getConversation(conversationId));
  },

  async unblockConversation(user, conversationId) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const currentUserId = Number(user.id);
    const blockedByUserId = Number(
      conversation?.blockedBy?.id || conversation?.blockedBy || 0
    );

    if (!blockedByUserId) {
      return await formatConversation(conversation);
    }

    if (blockedByUserId !== currentUserId) {
      throw new Error("Seul l'utilisateur qui a bloqué peut débloquer");
    }

    await strapi.entityService.update(CONVERSATION_ENTITY, Number(conversationId), {
      data: {
        blockedBy: null,
        blockedUser: null,
        blockedAt: null,
      },
    });

    await syncConversationToFirestore(conversationId);
    return await formatConversation(await getConversation(conversationId));
  },

  async deleteMessage(user, conversationId, messageId) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const userId = Number(user.id);

    const message = await strapi.db.query(MESSAGE_ENTITY).findOne({
      where: { id: Number(messageId), conversation: Number(conversation.id) },
      populate: ["sender"],
    });

    if (!message) {
      throw new Error("Message introuvable");
    }

    const senderId = Number(message?.sender?.id || message?.sender || 0);
    if (senderId !== userId) {
      throw new Error("Vous ne pouvez supprimer que vos propres messages");
    }
    const createdAt = Date.parse(message?.createdAt || "");
    if (Number.isFinite(createdAt) && Date.now() - createdAt > MESSAGE_DELETE_WINDOW_MS) {
      throw new Error("Vous pouvez supprimer un message pour tous uniquement dans les 10 minutes");
    }

    await strapi.entityService.delete(MESSAGE_ENTITY, Number(messageId));
    await deleteMessageFromFirestore(conversationId, messageId);

    return { deleted: true, id: Number(messageId), conversationId: Number(conversationId) };
  },

  async markAllMessagesRead(user, conversationId) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const userId = Number(user.id);

    const unreadMessages = await strapi.db.query(MESSAGE_ENTITY).findMany({
      where: {
        conversation: conversation.id,
        isRead: false,
      },
      populate: ["sender"],
    });

    const messageIdsToUpdate = unreadMessages
      .filter((message) => {
        const senderId = message.sender?.id || message.sender;
        return Number(senderId) !== userId;
      })
      .map((message) => message.id);

    for (const messageId of messageIdsToUpdate) {
      await strapi.db.query(MESSAGE_ENTITY).update({
        where: { id: messageId },
        data: { isRead: true },
      });
      await syncMessageReadStateToFirestore(conversation.id, messageId, true);
    }

    return {
      conversationId: conversation.id,
      updatedBy: userId,
      updatedCount: messageIdsToUpdate.length,
    };
  },

  async unreadCount(user, conversationId) {
    await ensureConversationAccess(user, conversationId);
    const userId = Number(user.id);

    const messages = await strapi.db.query(MESSAGE_ENTITY).findMany({
      where: {
        conversation: Number(conversationId),
        isRead: false,
      },
      populate: ["sender"],
    });

    const count = messages.filter((message) => {
      const senderId = message.sender?.id || message.sender;
      return Number(senderId) !== userId;
    }).length;

    return { unreadCount: count };
  },
};
