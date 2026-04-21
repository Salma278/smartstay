"use strict";

const Joi = require("joi");

const sendMessageSchema = Joi.object({
  conversationId: Joi.number().integer().positive().required(),
  content: Joi.string().min(1).max(4000).required(),
});

const createConversationSchema = Joi.object({
  participantUserId: Joi.number().integer().positive().required(),
  propertyId: Joi.number().integer().positive().allow(null),
});

module.exports = {
  sendMessageSchema,
  createConversationSchema,
};
