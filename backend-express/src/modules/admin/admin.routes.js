"use strict";

const { Router } = require("express");
const { authMiddleware } = require("../../middlewares/authMiddleware");
const { isAdmin } = require("../../middlewares/isAdmin");
const { validate } = require("../../middlewares/validate");
const controller = require("./admin.controller");
const {
  listUsersQuerySchema,
  updateUserStatusSchema,
  listPropertiesQuerySchema,
  validatePropertySchema,
  updatePropertySchema,
  detectListingSchema,
  listRoommatesQuerySchema,
  listConversationsQuerySchema,
  moderateMessageSchema,
  listAiLogsQuerySchema,
  listReportsQuerySchema,
  resolveReportSchema,
} = require("./admin.validation");

const router = Router();

router.use(authMiddleware, isAdmin);

router.get("/dashboard", controller.dashboard);

router.get("/users", validate(listUsersQuerySchema, "query"), controller.listUsers);
router.get("/users/:id", controller.getUser);
router.put("/users/:id/status", validate(updateUserStatusSchema), controller.updateUserStatus);
router.delete("/users/:id", controller.deleteUser);

router.get("/properties", validate(listPropertiesQuerySchema, "query"), controller.listProperties);
router.put("/properties/:id/validate", validate(validatePropertySchema), controller.validateProperty);
router.put("/properties/:id", validate(updatePropertySchema), controller.updateProperty);
router.delete("/properties/:id", controller.deleteProperty);
router.post("/properties/detect-suspicious", validate(detectListingSchema), controller.detectPropertyRisk);

router.get("/roommates", validate(listRoommatesQuerySchema, "query"), controller.listRoommates);
router.delete("/roommates/:id", controller.deleteRoommate);

router.get("/conversations", validate(listConversationsQuerySchema, "query"), controller.listConversations);
router.delete("/messages/:id", controller.deleteMessage);
router.post("/messages/moderate", validate(moderateMessageSchema), controller.moderateMessage);

router.get("/ai/logs", validate(listAiLogsQuerySchema, "query"), controller.listAiLogs);
router.get("/ai/errors", validate(listAiLogsQuerySchema, "query"), controller.listAiErrors);

router.get("/reports", validate(listReportsQuerySchema, "query"), controller.listReports);
router.put("/reports/:id", validate(resolveReportSchema), controller.resolveReport);

module.exports = router;
