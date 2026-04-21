"use strict";

const Joi = require("joi");

const chatSchema = Joi.object({
  message: Joi.string().min(2).max(5000).required(),
});

const recommendHousingSchema = Joi.object({
  query: Joi.string().max(1000).allow("", null),
  maxBudget: Joi.number().positive().allow(null),
  city: Joi.string().max(120).allow("", null),
  housingType: Joi.string().valid("studio", "apartment", "room", "colocation").allow(null),
  availableFrom: Joi.date().iso().allow(null),
  maxDistanceKm: Joi.number().min(0).max(100).allow(null),
  limit: Joi.number().integer().min(1).max(50).default(10),
});

const recommendRoommatesSchema = Joi.object({
  query: Joi.string().max(1000).allow("", null),
  city: Joi.string().max(120).allow("", null),
  maxBudget: Joi.number().positive().allow(null),
  preferredGender: Joi.string().valid("male", "female", "other", "prefer_not_to_say").allow(null),
  smokingPreference: Joi.boolean().allow(null),
  cleanlinessLevel: Joi.string().valid("low", "medium", "high").allow(null),
  schedule: Joi.string().valid("morning", "mixed", "night").allow(null),
  limit: Joi.number().integer().min(1).max(50).default(10),
});

const recommendationHistorySchema = Joi.object({
  limit: Joi.number().integer().min(1).max(100).default(20),
});

const comparePropertiesSchema = Joi.object({
  propertyIdA: Joi.number().integer().positive().required(),
  propertyIdB: Joi.number().integer().positive().required(),
});

const generateMessageSchema = Joi.object({
  targetType: Joi.string().valid("landlord", "roommate").required(),
  context: Joi.string().max(2000).required(),
  tone: Joi.string().valid("formal", "friendly", "neutral").default("formal"),
});

const analyzeListingSchema = Joi.object({
  propertyId: Joi.number().integer().positive().required(),
});

module.exports = {
  chatSchema,
  recommendHousingSchema,
  recommendRoommatesSchema,
  comparePropertiesSchema,
  generateMessageSchema,
  analyzeListingSchema,
  recommendationHistorySchema,
};
