"use strict";

const { UnauthorizedError, ForbiddenError } = require("@strapi/utils").errors;

module.exports = async (policyContext, config, { strapi }) => {
  const user = policyContext.state.user;

  if (!user || !user.id) {
    throw new UnauthorizedError("Utilisateur non connecté");
  }

  const fullUser = await strapi.db
    .query("plugin::users-permissions.user")
    .findOne({
      where: { id: user.id },
      populate: ["role"],
    });

  if (!fullUser) {
    throw new UnauthorizedError("Utilisateur introuvable");
  }

  if (fullUser.blocked) {
    throw new UnauthorizedError("Compte bloqué");
  }

  const normalizedUserRole = String(fullUser.user_role || "").trim().toLowerCase();
  const normalizedRoleName = String(fullUser.role?.name || "").trim().toLowerCase();
  const normalizedRoleType = String(fullUser.role?.type || "").trim().toLowerCase();
  const hasAdminRole =
    normalizedUserRole === "admin" ||
    normalizedRoleName === "admin" ||
    normalizedRoleType === "admin";

  if (!hasAdminRole) {
    throw new ForbiddenError("Accès réservé aux administrateurs");
  }

  policyContext.state.user = fullUser;
  return true;
};