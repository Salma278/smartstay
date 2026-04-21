"use strict";

const { Router } = require("express");
const { authMiddleware } = require("../../middlewares/authMiddleware");
const { validate } = require("../../middlewares/validate");
const controller = require("./messaging.controller");
const {
  sendMessageSchema,
  createConversationSchema,
} = require("./messaging.validation");

const router = Router();

router.post("/conversations", authMiddleware, validate(createConversationSchema), controller.createConversation);
router.get("/conversations", authMiddleware, controller.listConversations);
router.get("/conversations/:id/messages", authMiddleware, controller.getConversationMessages);
router.post("/messages", authMiddleware, validate(sendMessageSchema), controller.sendMessage);

module.exports = router;
