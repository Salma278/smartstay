"use strict";

const Joi = require("joi");

const registerSchema = Joi.object({
  fullName: Joi.string().min(2).max(120).required(),
  email: Joi.string().email().required(),
  password: Joi.string().min(8).max(64).required(),
  phone: Joi.string().max(30).allow("", null),
  role: Joi.string().valid("student", "landlord").default("student"),
});

const loginSchema = Joi.object({
  email: Joi.string().email().required(),
  password: Joi.string().required(),
});

module.exports = {
  registerSchema,
  loginSchema,
};
