"use strict";

const fs = require("fs");
const path = require("path");
const { UnauthorizedError, ForbiddenError } = require("@strapi/utils").errors;

const DEBUG_LOG = path.join(__dirname, "isStudent.log");
function debug(message, data) {
  try {
    fs.appendFileSync(DEBUG_LOG, `${new Date().toISOString()} ${message} ${JSON.stringify(data)}\n`);
  } catch (err) {
    // ignore
  }
}

module.exports = async (policyContext, config, { strapi }) => {
  const stateUser = policyContext.state.user;
  debug("policy-state-user=", stateUser);

  if (!stateUser || !stateUser.id) {
    throw new UnauthorizedError("Utilisateur non connecté");
  }

  const fullUser = await strapi.db
    .query("plugin::users-permissions.user")
    .findOne({
      where: { id: Number(stateUser.id) },
      populate: ["role"],
    });

  debug("full-user=", fullUser);

  if (!fullUser) {
    throw new UnauthorizedError("Utilisateur introuvable");
  }

  if (fullUser.blocked) {
    throw new UnauthorizedError("Compte bloqué");
  }

  const normalizedUserRole = String(fullUser.user_role || "").trim().toLowerCase();
  const normalizedRoleName = String(fullUser.role?.name || "").trim().toLowerCase();
  const normalizedRoleType = String(fullUser.role?.type || "").trim().toLowerCase();
  const hasStudentRole =
    normalizedUserRole === "student" ||
    normalizedRoleName === "student" ||
    normalizedRoleType === "student";

  debug("student-role-check=", {
    normalizedUserRole,
    normalizedRoleName,
    normalizedRoleType,
    hasStudentRole,
  });

  if (!hasStudentRole) {
    throw new ForbiddenError(
      `Accès réservé aux étudiants. rôle actuel: ${fullUser.user_role || fullUser.role?.name || fullUser.role?.type || "vide"}`
    );
  }

  policyContext.state.user = fullUser;
  return true;
};