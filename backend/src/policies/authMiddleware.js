"use strict";

const fs = require("fs");
const path = require("path");
const { UnauthorizedError } = require("@strapi/utils").errors;
const firebaseAdmin = require("../firebase/admin");

const DEBUG_LOG = path.join(__dirname, "authMiddleware.log");

function debug(message, data) {
  try {
    fs.appendFileSync(DEBUG_LOG, `${new Date().toISOString()} ${message} ${JSON.stringify(data)}\n`);
  } catch (err) {
    // ignore logging failures
  }
}

const ensureFirebaseInitialized = () => {
  try {
    firebaseAdmin.getFirestore();
  } catch (err) {
    debug("firebaseInitError=", { message: err.message, stack: err.stack });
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

  debug("authHeader=", authHeader);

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
    debug("strapiJwtVerifyFailed=", { message: error.message });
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
    debug("authError=", { message: "Aucun utilisateur trouvé pour le token fourni" });
    throw new UnauthorizedError("Authentification échouée");
  }

  if (user.blocked) {
    throw new UnauthorizedError("Compte bloqué");
  }

  debug("authenticatedUser=", {
    id: user.id,
    email: user.email,
    user_role: user.user_role,
    authSource,
  });
  policyContext.state.user = user;
  return true;
};