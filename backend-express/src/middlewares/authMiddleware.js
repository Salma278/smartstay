"use strict";

const { verifyToken } = require("../utils/jwt");
const { AppError } = require("../utils/appError");

function authMiddleware(req, _res, next) {
  const authHeader = req.headers.authorization || "";
  const token = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : null;
  if (!token) {
    return next(new AppError("Token manquant", 401));
  }

  try {
    const payload = verifyToken(token);
    req.user = payload;
    return next();
  } catch (_error) {
    return next(new AppError("Token invalide ou expiré", 401));
  }
}

module.exports = { authMiddleware };
