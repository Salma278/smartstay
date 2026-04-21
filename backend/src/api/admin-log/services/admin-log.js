"use strict";

const { createCoreService } = require("@strapi/strapi").factories;

module.exports = createCoreService("api::admin-log.admin-log");
