"use strict";

const Joi = require("joi");

const listUsersQuerySchema = Joi.object({
  role: Joi.string().valid("student", "landlord", "admin"),
  status: Joi.string().valid("active", "suspended", "banned"),
  search: Joi.string().max(120),
  page: Joi.number().integer().min(0).default(0),
  pageSize: Joi.number().integer().min(1).max(100).default(25),
});

const updateUserStatusSchema = Joi.object({
  status: Joi.string().valid("active", "suspended", "banned").required(),
  reason: Joi.string().max(500).allow("", null),
});

const listPropertiesQuerySchema = Joi.object({
  city: Joi.string().max(120),
  type: Joi.string().valid("studio", "apartment", "room", "colocation"),
  minPrice: Joi.number().min(0),
  maxPrice: Joi.number().min(0),
  status: Joi.string().valid("active", "paused", "deleted"),
  suspiciousOnly: Joi.boolean(),
  page: Joi.number().integer().min(0).default(0),
  pageSize: Joi.number().integer().min(1).max(100).default(25),
});

const validatePropertySchema = Joi.object({
  approved: Joi.boolean().required(),
  reason: Joi.string().max(500).allow("", null),
});

const updatePropertySchema = Joi.object({
  title: Joi.string().min(3).max(150),
  description: Joi.string().max(6000),
  city: Joi.string().max(120),
  address: Joi.string().max(255),
  rent_monthly: Joi.number().min(0),
  housing_type: Joi.string().valid("studio", "apartment", "room", "colocation"),
  available_from: Joi.date().iso(),
  is_furnished: Joi.boolean(),
  allows_smoking: Joi.boolean(),
  allows_pets: Joi.boolean(),
  suspicious_score: Joi.number().min(0).max(100),
  quality_score: Joi.number().min(0).max(100),
}).min(1);

const detectListingSchema = Joi.object({
  propertyId: Joi.number().integer().positive().required(),
});

const listRoommatesQuerySchema = Joi.object({
  city: Joi.string().max(120),
  search: Joi.string().max(120),
  page: Joi.number().integer().min(0).default(0),
  pageSize: Joi.number().integer().min(1).max(100).default(25),
});

const listConversationsQuerySchema = Joi.object({
  page: Joi.number().integer().min(0).default(0),
  pageSize: Joi.number().integer().min(1).max(100).default(25),
});

const moderateMessageSchema = Joi.object({
  message: Joi.string().min(1).max(4000).required(),
});

const listAiLogsQuerySchema = Joi.object({
  endpoint: Joi.string().max(120),
  userId: Joi.number().integer().positive(),
  page: Joi.number().integer().min(0).default(0),
  pageSize: Joi.number().integer().min(1).max(100).default(25),
});

const listReportsQuerySchema = Joi.object({
  status: Joi.string().valid("open", "investigating", "resolved", "dismissed"),
  page: Joi.number().integer().min(0).default(0),
  pageSize: Joi.number().integer().min(1).max(100).default(25),
});

const resolveReportSchema = Joi.object({
  status: Joi.string().valid("investigating", "resolved", "dismissed").required(),
  note: Joi.string().max(1000).allow("", null),
});

module.exports = {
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
};
