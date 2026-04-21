"use strict";

const Joi = require("joi");

const roommateProfileSchema = Joi.object({
  budgetMax: Joi.number().positive().required(),
  preferredCity: Joi.string().max(120).required(),
  genderPreference: Joi.string().valid("any", "male", "female").default("any"),
  smoking: Joi.boolean().required(),
  cleanlinessLevel: Joi.string().valid("low", "medium", "high").required(),
  scheduleType: Joi.string().valid("morning", "mixed", "night").required(),
  bio: Joi.string().max(800).allow("", null),
});

const searchRoommatesSchema = Joi.object({
  city: Joi.string().max(120),
  maxBudget: Joi.number().positive(),
  smokingPreference: Joi.boolean(),
  cleanlinessLevel: Joi.string().valid("low", "medium", "high"),
  schedule: Joi.string().valid("morning", "mixed", "night"),
  limit: Joi.number().integer().min(1).max(50).default(20),
  offset: Joi.number().integer().min(0).default(0),
});

module.exports = {
  roommateProfileSchema,
  searchRoommatesSchema,
};
