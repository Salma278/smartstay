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
    });

  if (!fullUser) {
    throw new UnauthorizedError("Utilisateur introuvable");
  }

  if (fullUser.blocked) {
    throw new UnauthorizedError("Compte bloqué");
  }

  if (fullUser.user_role !== "admin") {
    throw new ForbiddenError("Action refusée : accès réservé aux admins");
  }

  policyContext.state.user = fullUser;
  return true;
};