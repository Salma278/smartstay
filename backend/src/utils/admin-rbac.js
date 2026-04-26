"use strict";

const { ForbiddenError, UnauthorizedError } = require("@strapi/utils").errors;
const { normalizeZone } = require("./admin-zones");

const normalizeText = (value) => String(value || "").trim().toLowerCase();

const getAdminScope = (user) => {
  const userRole = normalizeText(user?.user_role);
  const adminRole = normalizeText(user?.admin_role);
  const adminStatus = normalizeText(user?.admin_status) || "active";
  const zone = normalizeZone(user?.admin_zone);

  const isSuperAdmin = userRole === "super_admin" || adminRole === "super_admin";
  const isAdmin = isSuperAdmin || userRole === "admin" || adminRole === "admin";

  return {
    isAdmin,
    isSuperAdmin,
    zone,
    adminStatus,
    userRole: userRole || "unknown",
    adminRole: adminRole || "admin",
  };
};

const ensureAdminAccountIsActive = (scope) => {
  if (!scope?.isAdmin) {
    throw new ForbiddenError("Accès réservé aux administrateurs");
  }
  if (scope.adminStatus === "inactive") {
    throw new UnauthorizedError("Compte administrateur désactivé");
  }
};

const ensureSuperAdmin = (scope) => {
  ensureAdminAccountIsActive(scope);
  if (!scope.isSuperAdmin) {
    throw new ForbiddenError("Accès réservé au super administrateur");
  }
};

const ensureZoneAllowed = (scope, targetZone) => {
  ensureAdminAccountIsActive(scope);

  if (scope.isSuperAdmin) return true;

  const normalizedTargetZone = normalizeZone(targetZone);
  if (!normalizedTargetZone) {
    throw new ForbiddenError("Zone de la ressource introuvable");
  }
  if (!scope.zone) {
    throw new ForbiddenError("Aucune zone administrateur assignée");
  }
  if (scope.zone !== normalizedTargetZone) {
    throw new ForbiddenError("Accès interdit hors de votre zone");
  }
  return true;
};

module.exports = {
  getAdminScope,
  ensureAdminAccountIsActive,
  ensureSuperAdmin,
  ensureZoneAllowed,
};

