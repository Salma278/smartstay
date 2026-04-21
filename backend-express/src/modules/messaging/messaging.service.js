"use strict";

const { query } = require("../../config/db");
const { AppError } = require("../../utils/appError");

async function ensureConversationAccess(conversationId, userId) {
  const rows = await query(
    `SELECT c.id
     FROM conversations c
     JOIN conversation_participants cp ON cp.conversation_id = c.id
     WHERE c.id = :conversationId AND cp.user_id = :userId
     LIMIT 1`,
    { conversationId, userId }
  );

  if (rows.length === 0) {
    throw new AppError("Conversation introuvable ou accès refusé", 403);
  }
}

async function createConversation(userId, payload) {
  if (userId === payload.participantUserId) {
    throw new AppError("Impossible de créer une conversation avec soi-même", 400);
  }

  const existing = await query(
    `SELECT c.id
     FROM conversations c
     JOIN conversation_participants cp1 ON cp1.conversation_id = c.id AND cp1.user_id = :userId
     JOIN conversation_participants cp2 ON cp2.conversation_id = c.id AND cp2.user_id = :otherUserId
     WHERE (:propertyId IS NULL OR c.property_id = :propertyId)
     LIMIT 1`,
    {
      userId,
      otherUserId: payload.participantUserId,
      propertyId: payload.propertyId || null,
    }
  );

  if (existing.length > 0) {
    return getConversationMessages(existing[0].id, userId);
  }

  const convo = await query(
    `INSERT INTO conversations (property_id, created_by_user_id)
     VALUES (:propertyId, :createdByUserId)`,
    {
      propertyId: payload.propertyId || null,
      createdByUserId: userId,
    }
  );

  const conversationId = convo.insertId;
  await query(
    `INSERT INTO conversation_participants (conversation_id, user_id)
     VALUES (:conversationId, :userId), (:conversationId, :otherUserId)`,
    { conversationId, userId, otherUserId: payload.participantUserId }
  );

  return getConversationMessages(conversationId, userId);
}

async function sendMessage(userId, payload) {
  await ensureConversationAccess(payload.conversationId, userId);

  const result = await query(
    `INSERT INTO messages (conversation_id, sender_user_id, content)
     VALUES (:conversationId, :senderUserId, :content)`,
    {
      conversationId: payload.conversationId,
      senderUserId: userId,
      content: payload.content,
    }
  );

  return query(
    `SELECT m.id, m.conversation_id, m.sender_user_id, u.full_name AS sender_name,
            m.content, m.created_at
     FROM messages m
     JOIN users u ON u.id = m.sender_user_id
     WHERE m.id = :messageId
     LIMIT 1`,
    { messageId: result.insertId }
  ).then((rows) => rows[0]);
}

async function listConversations(userId) {
  return query(
    `SELECT c.id, c.property_id, c.created_at, c.updated_at,
            p.title AS property_title,
            last_msg.content AS last_message,
            last_msg.created_at AS last_message_at
     FROM conversations c
     JOIN conversation_participants cp ON cp.conversation_id = c.id
     LEFT JOIN properties p ON p.id = c.property_id
     LEFT JOIN messages last_msg ON last_msg.id = (
       SELECT m2.id
       FROM messages m2
       WHERE m2.conversation_id = c.id
       ORDER BY m2.created_at DESC
       LIMIT 1
     )
     WHERE cp.user_id = :userId
     ORDER BY COALESCE(last_msg.created_at, c.created_at) DESC`,
    { userId }
  );
}

async function getConversationMessages(conversationId, userId) {
  await ensureConversationAccess(conversationId, userId);

  const conversationRows = await query(
    `SELECT c.id, c.property_id, c.created_at, c.updated_at, p.title AS property_title
     FROM conversations c
     LEFT JOIN properties p ON p.id = c.property_id
     WHERE c.id = :conversationId
     LIMIT 1`,
    { conversationId }
  );

  const participants = await query(
    `SELECT u.id, u.full_name, u.email, u.role
     FROM conversation_participants cp
     JOIN users u ON u.id = cp.user_id
     WHERE cp.conversation_id = :conversationId`,
    { conversationId }
  );

  const messages = await query(
    `SELECT m.id, m.sender_user_id, u.full_name AS sender_name, m.content, m.created_at
     FROM messages m
     JOIN users u ON u.id = m.sender_user_id
     WHERE m.conversation_id = :conversationId
     ORDER BY m.created_at ASC`,
    { conversationId }
  );

  return {
    ...(conversationRows[0] || { id: conversationId }),
    participants,
    messages,
  };
}

module.exports = {
  createConversation,
  sendMessage,
  listConversations,
  getConversationMessages,
};
