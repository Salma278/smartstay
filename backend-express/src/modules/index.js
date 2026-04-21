"use strict";

const { Router } = require("express");
const authRoutes = require("./auth/auth.routes");
const userRoutes = require("./users/users.routes");
const propertyRoutes = require("./properties/properties.routes");
const roommateRoutes = require("./roommates/roommates.routes");
const messagingRoutes = require("./messaging/messaging.routes");
const aiRoutes = require("./ai/ai.routes");
const adminRoutes = require("./admin/admin.routes");

const router = Router();

router.use("/auth", authRoutes);
router.use("/users", userRoutes);
router.use("/properties", propertyRoutes);
router.use("/roommates", roommateRoutes);
router.use("/messaging", messagingRoutes);
router.use("/ai", aiRoutes);
router.use("/admin", adminRoutes);

module.exports = router;
