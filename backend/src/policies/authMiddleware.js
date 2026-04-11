"use strict";

const { UnauthorizedError } = require("@strapi/utils").errors;

module.exports = async (policyContext, config, { strapi }) => {
  const authHeader = policyContext.request.header.authorization;

  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    throw new UnauthorizedError("Token manquant ou invalide");
  }

  const token = authHeader.split(" ")[1];

  if (!token) {
    throw new UnauthorizedError("Token manquant ou invalide");
  }

  try {
    const payload = await strapi.plugins["users-permissions"].services.jwt.verify(token);

    if (!payload || !payload.id) {
      throw new UnauthorizedError("Token invalide");
    }

    const user = await strapi.db.query("plugin::users-permissions.user").findOne({
      where: { id: payload.id },
    });

    if (!user) {
      throw new UnauthorizedError("Utilisateur introuvable");
    }

    policyContext.state.user = user;
    return true;
  } catch (err) {
    throw new UnauthorizedError("Authentification échouée");
  }
};