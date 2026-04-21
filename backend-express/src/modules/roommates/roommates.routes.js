"use strict";

const { Router } = require("express");
const { authMiddleware } = require("../../middlewares/authMiddleware");
const { validate } = require("../../middlewares/validate");
const controller = require("./roommates.controller");
const { roommateProfileSchema, searchRoommatesSchema } = require("./roommates.validation");

const router = Router();

router.post("/profile", authMiddleware, validate(roommateProfileSchema), controller.createOrUpdateProfile);
router.get("/search", authMiddleware, validate(searchRoommatesSchema, "query"), controller.search);
router.get("/suggestions", authMiddleware, validate(searchRoommatesSchema, "query"), controller.search);

module.exports = router;
