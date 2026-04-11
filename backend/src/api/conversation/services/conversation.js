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
};

const MESSAGE_POPULATE = {
  sender: true,
  attachment: true,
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

const ensureConversationAccess = async (user, conversationId) => {
  const conversation = await strapi.db
    .query("api::conversation.conversation")
    .findOne({
      where: { id: Number(conversationId) },
      populate: CONVERSATION_POPULATE,
    });

  if (!conversation) {
    throw new Error("Conversation introuvable");
  }

  const userId = Number(user.id);
  const studentId = conversation.student?.id || conversation.student;
  const ownerId = conversation.owner?.id || conversation.owner;

  if (studentId !== userId && ownerId !== userId) {
    throw new Error("Accès refusé à cette conversation");
  }

  return conversation;
};

module.exports = {
  async createOrGet(user, data) {
    const logementId = Number(data.logementId || data.logement);

    if (!logementId) {
      throw new Error("logementId requis");
    }

    const logement = await strapi.db.query("api::logement.logement").findOne({
      where: { id: logementId },
      populate: {
        owner: {
          populate: ["user"],
        },
        images: true,
      },
    });

    if (!logement) {
      throw new Error("Logement introuvable");
    }

    const userId = Number(user.id);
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

      const targetStudentId = Number(data.studentId);

      if (!targetStudentId) {
        throw new Error("studentId requis pour le propriétaire");
      }

      studentUserId = targetStudentId;
    } else {
      throw new Error("Profil utilisateur invalide");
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

    return await strapi.entityService.create(
      "api::conversation.conversation",
      {
        data: {
          logement: logementId,
          student: studentUserId,
          owner: ownerUserId,
          lastMessage: null,
          lastMessageAt: new Date().toISOString(),
        },
        populate: CONVERSATION_POPULATE,
      }
    );
  },

  async getMyConversations(user) {
    const userId = Number(user.id);

    return await strapi.db.query("api::conversation.conversation").findMany({
      where: {
        $or: [{ student: userId }, { owner: userId }],
      },
      populate: CONVERSATION_POPULATE,
      orderBy: { lastMessageAt: "desc" },
    });
  },

  async getMessages(user, conversationId) {
    await ensureConversationAccess(user, conversationId);

    return await strapi.db.query("api::message.message").findMany({
      where: {
        conversation: Number(conversationId),
      },
      populate: MESSAGE_POPULATE,
      orderBy: { createdAt: "asc" },
    });
  },

  async sendMessage(user, conversationId, data, files = null) {
    await ensureConversationAccess(user, conversationId);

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
};