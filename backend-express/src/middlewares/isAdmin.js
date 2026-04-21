"use strict";

const { query } = require("../config/db");
const { AppError } = require("../utils/appError");

async function isAdmin(req, _res, next) {
  try {
    if (!req.user?.userId) {
      return next(new AppError("Accès refusé", 403));
    }

    const rows = await query(
      `SELECT u.id, u.role, a.admin_role
       FROM users u
       LEFT JOIN admins a ON a.user_id = u.id AND a.is_active = 1
       WHERE u.id = :userId
       LIMIT 1`,
      { userId: req.user.userId }
    );

    if (rows.length === 0) {
      return next(new AppError("Utilisateur introuvable", 404));
    }

    const user = rows[0];
    const isAdminRole = user.role === "admin";
    const adminRole = user.admin_role || "admin";

    if (!isAdminRole) {
      return next(new AppError("Permissions administrateur requises", 403));
    }

    req.admin = {
      userId: user.id,
      role: adminRole,
      isSuperAdmin: adminRole === "super_admin",
    };

    return next();
  } catch (error) {
    return next(error);
  }
}

module.exports = { isAdmin };
