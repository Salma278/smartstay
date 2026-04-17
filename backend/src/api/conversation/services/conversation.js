"use strict";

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
};

const MESSAGE_POPULATE = {
  sender: true,
  attachment: true,
  repliedTo: true,
  conversation: {
    populate: {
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
    },
  },
};

const getOwnerProfileByUserId = async (userId) => {
  return await strapi.db.query("api::owner.owner").findOne({
    where: { user: Number(userId) },
    populate: ["user"],
  });
};

const getStudentProfileByUserId = async (userId) => {
  return await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { user: Number(userId) },
    populate: ["user"],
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
  const conversation = await strapi.db
    .query("api::conversation.conversation")
    .findOne({
      where: { id: Number(conversationId) },
      populate: CONVERSATION_POPULATE,
    });

  if (!conversation) {
    throw new Error("Conversation introuvable");
  }

  return conversation;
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

module.exports = {
  async createConversation(user, data) {
    const userId = Number(user.id);
    const logementId = Number(data.logementId || data.logement || 0);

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

      if (studentProfile) {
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
          const studentProfileById = await getStudentProfileByProfileId(
            data.studentId
          );

          if (!studentProfileById?.user?.id) {
            throw new Error("Étudiant introuvable");
          }

          resolvedStudentUserId = Number(studentProfileById.user.id);
        }

        if (!resolvedStudentUserId) {
          throw new Error(
            "studentId ou studentUserId requis pour le propriétaire"
          );
        }

        const studentUser = await strapi.db
          .query("plugin::users-permissions.user")
          .findOne({
            where: { id: resolvedStudentUserId },
          });

        if (!studentUser) {
          throw new Error("Utilisateur étudiant introuvable");
        }

        studentUserId = resolvedStudentUserId;
      } else {
        throw new Error("Profil utilisateur invalide pour ce logement");
      }

      const existingConversation = await strapi.db
        .query("api::conversation.conversation")
        .findOne({
          where: {
            logement: logementId,
            student: studentUserId,
            owner: ownerUserId,
          },
          populate: CONVERSATION_POPULATE,
        });

      if (existingConversation) {
        return existingConversation;
      }

      const participantKey = buildParticipantKey(
        [studentUserId, ownerUserId],
        logementId
      );

      return await strapi.entityService.create(
        "api::conversation.conversation",
        {
          data: {
            logement: logementId,
            student: studentUserId,
            owner: ownerUserId,
            participantKeys: participantKey,
            lastMessage: null,
            lastMessageAt: new Date().toISOString(),
          },
          populate: CONVERSATION_POPULATE,
        }
      );
    }

    const cleanParticipantIds = Array.from(new Set(participantIds));
    const participantKey = buildParticipantKey(cleanParticipantIds);

    const existingConversation = await strapi.db
      .query("api::conversation.conversation")
      .findOne({
        where: {
          participantKeys: participantKey,
        },
        populate: CONVERSATION_POPULATE,
      });

    if (existingConversation) {
      return existingConversation;
    }

    return await strapi.entityService.create("api::conversation.conversation", {
      data: {
        participantKeys: participantKey,
        participants: cleanParticipantIds.map((id) => ({ id })),
        lastMessage: null,
        lastMessageAt: new Date().toISOString(),
      },
      populate: CONVERSATION_POPULATE,
    });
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

    if (query.participantId) {
      const participantId = Number(query.participantId);

      if (!Number.isNaN(participantId)) {
        const role = query.participantRole;

        if (role === "student") {
          where.student = participantId;
        } else if (role === "owner") {
          where.owner = participantId;
        } else if (role === "participant") {
          where.participants = participantId;
        } else {
          where.$or = [
            { student: participantId },
            { owner: participantId },
            { participants: participantId },
          ];
        }
      }
    } else if (query.participantRole) {
      const role = query.participantRole;

      if (role === "student") {
        where.student = userId;
      } else if (role === "owner") {
        where.owner = userId;
      } else if (role === "participant") {
        where.participants = userId;
      }
    }

    if (query.logementId) {
      where.logement = Number(query.logementId);
    }

    if (query.createdAtFrom || query.createdAtTo) {
      const createdAt = {};

      if (query.createdAtFrom) {
        createdAt.$gte = new Date(query.createdAtFrom).toISOString();
      }

      if (query.createdAtTo) {
        createdAt.$lte = new Date(query.createdAtTo).toISOString();
      }

      if (Object.keys(createdAt).length > 0) {
        where.createdAt = createdAt;
      }
    }

    let conversations = await strapi.db
      .query("api::conversation.conversation")
      .findMany({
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

      return true;
    });

    const total = conversations.length;
    const paginated = conversations.slice(start, start + pageSize);

    return {
      data: paginated,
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

    return conversation;
  },

  async getParticipants(user, conversationId) {
    const conversation = await this.getConversationById(user, conversationId);

    return {
      student: conversation.student,
      owner: conversation.owner,
      participants: conversation.participants,
    };
  },

  async addParticipant(user, conversationId, userIdToAdd) {
    const conversation = await this.getConversationById(user, conversationId);
    const addUserId = normalizeUserId(userIdToAdd);

    if (!addUserId) {
      throw new Error("userId requis");
    }

    const existingIds = normalizeParticipants(conversation);

    if (existingIds.includes(addUserId)) {
      return conversation;
    }

    const allParticipantIds = [...existingIds, addUserId];
    const participantKey = buildParticipantKey(
      allParticipantIds,
      conversation.logement?.id || conversation.logement
    );

    await strapi.entityService.update(
      "api::conversation.conversation",
      conversation.id,
      {
        data: {
          participants: { connect: [{ id: addUserId }] },
          participantKeys: participantKey,
        },
      }
    );

    return await getConversation(conversationId);
  },

  async removeParticipant(user, conversationId, userIdToRemove) {
    const conversation = await this.getConversationById(user, conversationId);
    const removeUserId = normalizeUserId(userIdToRemove);

    if (!removeUserId) {
      throw new Error("userId requis");
    }

    const studentId = conversation.student?.id || conversation.student;
    const ownerId = conversation.owner?.id || conversation.owner;

    if (removeUserId === studentId || removeUserId === ownerId) {
      throw new Error(
        "Impossible de supprimer l'étudiant ou le propriétaire principal"
      );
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

    await strapi.entityService.update(
      "api::conversation.conversation",
      conversation.id,
      {
        data: {
          participants: { disconnect: [{ id: removeUserId }] },
          participantKeys: participantKey,
        },
      }
    );

    return await getConversation(conversationId);
  },

  async archiveConversation(user, conversationId) {
    const conversation = await this.getConversationById(user, conversationId);
    const userId = Number(user.id);

    if (isArchivedByUser(conversation, userId)) {
      return conversation;
    }

    await strapi.entityService.update(
      "api::conversation.conversation",
      conversation.id,
      {
        data: {
          archivedBy: { connect: [{ id: userId }] },
        },
      }
    );

    return await getConversation(conversationId);
  },

  async unarchiveConversation(user, conversationId) {
    const conversation = await this.getConversationById(user, conversationId);
    const userId = Number(user.id);

    if (!isArchivedByUser(conversation, userId)) {
      return conversation;
    }

    await strapi.entityService.update(
      "api::conversation.conversation",
      conversation.id,
      {
        data: {
          archivedBy: { disconnect: [{ id: userId }] },
        },
      }
    );

    return await getConversation(conversationId);
  },

  async deleteConversation(user, conversationId) {
    const conversation = await this.getConversationById(user, conversationId);
    const userId = Number(user.id);

    if (isDeletedByUser(conversation, userId)) {
      return conversation;
    }

    await strapi.entityService.update(
      "api::conversation.conversation",
      conversation.id,
      {
        data: {
          deletedBy: { connect: [{ id: userId }] },
        },
      }
    );

    return await getConversation(conversationId);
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
    const pageSize = Math.min(Math.max(Number(query.pageSize) || 20, 1), 100);
    const start = (page - 1) * pageSize;
    const sortBy = ["createdAt"].includes(query.sortBy)
      ? query.sortBy
      : "createdAt";
    const sortOrder = query.sortOrder === "asc" ? "asc" : "desc";

    const data = await strapi.db.query("api::message.message").findMany({
      where,
      populate: MESSAGE_POPULATE,
      orderBy: { [sortBy]: sortOrder },
      start,
      limit: pageSize,
    });

    const total = await strapi.db.query("api::message.message").count({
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

  async sendMessage(user, conversationId, data, files = null) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const text = (data?.text || "").trim();

    if (!text && !files) {
      throw new Error("Message vide");
    }

    const message = await strapi.entityService.create("api::message.message", {
      data: {
        conversation: Number(conversationId),
        sender: Number(user.id),
        text: text || null,
        isRead: false,
      },
      populate: MESSAGE_POPULATE,
    });

    const fileInput =
      files?.attachment ||
      files?.file ||
      files?.["files.attachment"] ||
      files?.["files.file"] ||
      files?.files?.attachment ||
      files?.files?.file ||
      null;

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

    await strapi.db.query("api::conversation.conversation").update({
      where: { id: Number(conversationId) },
      data: {
        lastMessage: text || "Pièce jointe",
        lastMessageAt: new Date().toISOString(),
      },
    });

    return await strapi.db.query("api::message.message").findOne({
      where: { id: message.id },
      populate: MESSAGE_POPULATE,
    });
  },

  async markAllMessagesRead(user, conversationId) {
    const conversation = await ensureConversationAccess(user, conversationId);
    const userId = Number(user.id);

    const unreadMessages = await strapi.db.query("api::message.message").findMany({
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

    if (!messageIdsToUpdate.length) {
      return {
        conversationId: conversation.id,
        updatedBy: userId,
        updatedCount: 0,
      };
    }

    for (const messageId of messageIdsToUpdate) {
      await strapi.db.query("api::message.message").update({
        where: { id: messageId },
        data: { isRead: true },
      });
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

    const messages = await strapi.db.query("api::message.message").findMany({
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