"use strict";

const { Router } = require("express");
const { authMiddleware } = require("../../middlewares/authMiddleware");
const controller = require("./users.controller");

const router = Router();

router.get("/me", authMiddleware, controller.getMe);

module.exports = router;
