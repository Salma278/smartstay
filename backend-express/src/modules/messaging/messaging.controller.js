"use strict";

const service = require("./messaging.service");

async function createConversation(req, res, next) {
  try {
    const data = await service.createConversation(req.user.userId, req.body);
    res.status(201).json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function sendMessage(req, res, next) {
  try {
    const data = await service.sendMessage(req.user.userId, req.body);
    res.status(201).json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function listConversations(req, res, next) {
  try {
    const data = await service.listConversations(req.user.userId);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function getConversationMessages(req, res, next) {
  try {
    const data = await service.getConversationMessages(
      Number(req.params.id),
      req.user.userId
    );
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

module.exports = {
  createConversation,
  sendMessage,
  listConversations,
  getConversationMessages,
};
