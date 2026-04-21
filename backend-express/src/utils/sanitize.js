"use strict";

const xss = require("xss");

function sanitizeValue(value) {
  if (typeof value === "string") {
    return xss(value.trim());
  }
  if (Array.isArray(value)) {
    return value.map(sanitizeValue);
  }
  if (value && typeof value === "object") {
    return Object.fromEntries(
      Object.entries(value).map(([key, val]) => [key, sanitizeValue(val)])
    );
  }
  return value;
}

function sanitizeBody(req, _res, next) {
  if (req.body) {
    req.body = sanitizeValue(req.body);
  }
  next();
}

module.exports = {
  sanitizeValue,
  sanitizeBody,
};
