"use strict";

const MESSAGE_POPULATE = {
  sender: true,
  attachment: true,
  repliedTo: true,
  conversation: {
    populate: {
      logement: true,
      student: true,
      owner: true,
      participants: true,
      archivedBy: true,
      deletedBy: true,
    },
  },
};

const ensureConversationAccess = (conversation, userId) => {
  const participantIds = new Set();

  if (conversation.student) participantIds.add(conversation.student.id || conversation.student);
  if (conversation.owner) participantIds.add(conversation.owner.id || conversation.owner);
  if (Array.isArray(conversation.participants)) {
    conversation.participants.forEach((user) => participantIds.add(user.id));
  }

  if (!participantIds.has(userId)) {
    throw new Error("Accès refusé à cette conversation");
  }

  if (Array.isArray(conversation.deletedBy)) {
    const deleted = conversation.deletedBy.some((user) => user.id === userId);
    if (deleted) {
      throw new Error("Conversation introuvable");
    }
  }
};

const getMessage = async (messageId) => {
  const message = await strapi.db.query("api::message.message").findOne({
    where: { id: Number(messageId) },
    populate: MESSAGE_POPULATE,
  });

  if (!message) {
    throw new Error("Message introuvable");
  }

  return message;
};

const getConversation = async (conversationId) => {
  const conversation = await strapi.db.query("api::conversation.conversation").findOne({
    where: { id: Number(conversationId) },
    populate: {
      student: true,
      owner: true,
      participants: true,
      archivedBy: true,
      deletedBy: true,
    },
  });

  if (!conversation) {
    throw new Error("Conversation introuvable");
  }

  return conversation;
};

module.exports = {
  async getById(user, messageId) {
    const message = await getMessage(messageId);
    const conversation = message.conversation;

    ensureConversationAccess(conversation, Number(user.id));
    return message;
  },

  async update(user, messageId, data) {
    const message = await getMessage(messageId);
    const senderId = message.sender?.id || message.sender;

    if (Number(user.id) !== Number(senderId)) {
      throw new Error("Vous ne pouvez modifier que vos propres messages");
    }

    const text = data?.text?.trim();
    if (!text) {
      throw new Error("Le message ne peut pas être vide");
    }

    return await strapi.entityService.update("api::message.message", message.id, {
      data: {
        text,
      },
      populate: MESSAGE_POPULATE,
    });
  },

  async delete(user, messageId) {
    const message = await getMessage(messageId);
    const senderId = message.sender?.id || message.sender;

    if (Number(user.id) !== Number(senderId)) {
      throw new Error("Vous ne pouvez supprimer que vos propres messages");
    }

    return await strapi.entityService.delete("api::message.message", message.id);
  },

  async markAsRead(user, messageId) {
    const message = await getMessage(messageId);
    ensureConversationAccess(message.conversation, Number(user.id));

    return await strapi.entityService.update("api::message.message", message.id, {
      data: {
        isRead: true,
      },
      populate: MESSAGE_POPULATE,
    });
  },

  async addAttachment(user, messageId, files) {
    const message = await getMessage(messageId);
    ensureConversationAccess(message.conversation, Number(user.id));

    const fileInput =
      files?.attachment || files?.file || files?.["files.attachment"] || files?.["files.file"] || null;

    if (!fileInput) {
      throw new Error("Aucun fichier fourni");
    }

    const fileArray = Array.isArray(fileInput) ? fileInput : [fileInput];

    await strapi.plugin("upload").service("upload").upload({
      data: {
        refId: message.id,
        ref: "api::message.message",
        field: "attachment",
      },
      files: [fileArray[0]],
    });

    return await getMessage(message.id);
  },

  async removeAttachment(user, messageId, attachmentId) {
    const message = await getMessage(messageId);
    ensureConversationAccess(message.conversation, Number(user.id));

    if (!message.attachment || Number(message.attachment.id) !== Number(attachmentId)) {
      throw new Error("Pièce jointe introuvable pour ce message");
    }

    await strapi.entityService.update("api::message.message", message.id, {
      data: {
        attachment: null,
      },
    });

    return await getMessage(message.id);
  },

  async reply(user, messageId, data, files = null) {
    const message = await getMessage(messageId);
    const conversation = await getConversation(message.conversation.id || message.conversation);
    ensureConversationAccess(conversation, Number(user.id));

    const text = (data?.text || "").trim();
    if (!text && !files) {
      throw new Error("Réponse vide");
    }

    const createdMessage = await strapi.entityService.create("api::message.message", {
      data: {
        conversation: conversation.id,
        sender: Number(user.id),
        text: text || null,
        repliedTo: message.id,
        isRead: false,
      },
      populate: MESSAGE_POPULATE,
    });

    const fileInput =
      files?.attachment || files?.file || files?.["files.attachment"] || files?.["files.file"] || null;

    if (fileInput) {
      const fileArray = Array.isArray(fileInput) ? fileInput : [fileInput];

      await strapi.plugin("upload").service("upload").upload({
        data: {
          refId: createdMessage.id,
          ref: "api::message.message",
          field: "attachment",
        },
        files: [fileArray[0]],
      });
    }

    return await getMessage(createdMessage.id);
  },

  async unreadCount(user, conversationId) {
    const conversation = await getConversation(conversationId);
    ensureConversationAccess(conversation, Number(user.id));

    const results = await strapi.db.query("api::message.message").count({
      where: {
        conversation: Number(conversationId),
        isRead: false,
        sender: { $ne: Number(user.id) },
      },
    });

    return { unreadCount: results };
  },
};
