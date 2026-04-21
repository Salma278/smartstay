"use strict";

const { Router } = require("express");
const { authMiddleware } = require("../../middlewares/authMiddleware");
const { validate } = require("../../middlewares/validate");
const controller = require("./ai.controller");
const {
  chatSchema,
  recommendHousingSchema,
  recommendRoommatesSchema,
  comparePropertiesSchema,
  generateMessageSchema,
  analyzeListingSchema,
  recommendationHistorySchema,
} = require("./ai.validation");

const router = Router();

router.post("/chat", authMiddleware, validate(chatSchema), controller.chat);
router.get(
  "/history",
  authMiddleware,
  validate(recommendationHistorySchema, "query"),
  controller.recommendationHistory
);
router.post(
  "/recommend-housing",
  authMiddleware,
  validate(recommendHousingSchema),
  controller.recommendHousing
);
router.post(
  "/recommend-roommates",
  authMiddleware,
  validate(recommendRoommatesSchema),
  controller.recommendRoommates
);
router.post(
  "/compare-properties",
  authMiddleware,
  validate(comparePropertiesSchema),
  controller.compareProperties
);
router.post(
  "/generate-message",
  authMiddleware,
  validate(generateMessageSchema),
  controller.generateMessage
);
router.post(
  "/analyze-listing",
  authMiddleware,
  validate(analyzeListingSchema),
  controller.analyzeListing
);

module.exports = router;
