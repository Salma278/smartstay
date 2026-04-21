"use strict";

const { logger } = require("../utils/logger");

function notFoundHandler(_req, res) {
  res.status(404).json({
    success: false,
    message: "Route introuvable",
  });
}

function errorHandler(err, req, res, _next) {
  const status = err.statusCode || 500;
  logger.error("API error", {
    path: req.path,
    method: req.method,
    status,
    message: err.message,
    details: err.details || null,
  });

  res.status(status).json({
    success: false,
    message: err.message || "Erreur interne serveur",
    ...(err.details ? { details: err.details } : {}),
  });
}

module.exports = {
  notFoundHandler,
  errorHandler,
};
