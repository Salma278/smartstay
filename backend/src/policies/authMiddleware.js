"use strict";

const { UnauthorizedError } = require("@strapi/utils").errors;
const firebaseAdmin = require("../firebase/admin");

const ensureFirebaseInitialized = () => {
  try {
    firebaseAdmin.getFirestore();
  } catch (err) {
    if (global.strapi?.log) {
      global.strapi.log.warn("Firebase init warning in auth middleware", {
        message: err.message,
      });
    }
  }
};

const verifyFirebaseToken = async (token) => {
  try {
    ensureFirebaseInitialized();
    return await firebaseAdmin.admin.auth().verifyIdToken(token);
  } catch (err) {
    return null;
  }
};

module.exports = async (policyContext, config, { strapi }) => {
  const authHeader =
    policyContext.request?.header?.authorization ||
    policyContext.request?.headers?.authorization ||
    "";

  const header = String(authHeader || "").trim();
  if (!header.toLowerCase().startsWith("bearer ")) {
    throw new UnauthorizedError("Token manquant ou invalide");
  }

  let token = header.slice(7).trim();
  if (token.startsWith('"') && token.endsWith('"')) {
    token = token.slice(1, -1).trim();
  }

  if (!token) {
    throw new UnauthorizedError("Token manquant ou invalide");
  }

  let user = null;
  let authSource = null;

  try {
    const decoded = await strapi.plugins["users-permissions"].services.jwt.verify(token);
    const userId = Number(decoded.id ?? decoded.userId);

    if (userId) {
      user = await strapi.db.query("plugin::users-permissions.user").findOne({
        where: { id: userId },
        populate: ["role"],
      });
      authSource = "strapi";
    }
  } catch (error) {
    // continue fallback with Firebase token verification
  }

  if (!user) {
    const firebaseDecoded = await verifyFirebaseToken(token);
    if (firebaseDecoded?.email) {
      user = await strapi.db.query("plugin::users-permissions.user").findOne({
        where: { email: firebaseDecoded.email },
        populate: ["role"],
      });
      authSource = "firebase";
    }
  }

  if (!user) {
    throw new UnauthorizedError("Authentification échouée");
  }

  if (user.blocked) {
    throw new UnauthorizedError("Compte bloqué");
  }

  policyContext.state.user = user;
  return true;
};
