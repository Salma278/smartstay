"use strict";

const { Router } = require("express");
const { authMiddleware } = require("../../middlewares/authMiddleware");
const { validate } = require("../../middlewares/validate");
const controller = require("./properties.controller");
const {
  createPropertySchema,
  listPropertiesQuerySchema,
} = require("./properties.validation");

const router = Router();

router.get("/", validate(listPropertiesQuerySchema, "query"), controller.listProperties);
router.get("/:id", controller.getProperty);
router.post("/", authMiddleware, validate(createPropertySchema), controller.createProperty);
router.post("/:id/favorite", authMiddleware, controller.addFavorite);

module.exports = router;
