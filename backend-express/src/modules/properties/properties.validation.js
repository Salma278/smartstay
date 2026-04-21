"use strict";

const Joi = require("joi");

const createPropertySchema = Joi.object({
  title: Joi.string().min(5).max(150).required(),
  description: Joi.string().min(10).required(),
  city: Joi.string().max(120).required(),
  address: Joi.string().max(255).required(),
  latitude: Joi.number().allow(null),
  longitude: Joi.number().allow(null),
  rentMonthly: Joi.number().positive().required(),
  currency: Joi.string().valid("TND", "EUR", "USD").default("TND"),
  housingType: Joi.string().valid("studio", "apartment", "room", "colocation").required(),
  roomsCount: Joi.number().integer().min(1).required(),
  availableFrom: Joi.date().iso().required(),
  isFurnished: Joi.boolean().default(false),
  allowsSmoking: Joi.boolean().default(false),
  allowsPets: Joi.boolean().default(false),
  nearUniversityKm: Joi.number().min(0).allow(null),
  suspiciousScore: Joi.number().min(0).max(100).default(0),
});

const listPropertiesQuerySchema = Joi.object({
  city: Joi.string().max(120),
  maxBudget: Joi.number().positive(),
  housingType: Joi.string().valid("studio", "apartment", "room", "colocation"),
  availableFrom: Joi.date().iso(),
  minScore: Joi.number().min(0).max(100),
  limit: Joi.number().integer().min(1).max(100).default(20),
  offset: Joi.number().integer().min(0).default(0),
});

module.exports = {
  createPropertySchema,
  listPropertiesQuerySchema,
};
