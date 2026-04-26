"use strict";

const { UnauthorizedError, ForbiddenError } = require("@strapi/utils").errors;
const { getAdminScope, ensureAdminAccountIsActive } = require("../utils/admin-rbac");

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

  const hasAdminRoleByPlugin =
    normalizedRoleName === "admin" || normalizedRoleType === "admin";
  const hasAdminRoleByApp =
    normalizedUserRole === "admin" || normalizedUserRole === "super_admin";
  const hasAdminRole = hasAdminRoleByApp || hasAdminRoleByPlugin;

  if (!hasAdminRole) {
    throw new ForbiddenError("Accès réservé aux administrateurs");
  }

  const scope = getAdminScope(fullUser);
  ensureAdminAccountIsActive(scope);

  policyContext.state.user = fullUser;
  policyContext.state.adminScope = scope;
  return true;
};
