"use strict";

const { ForbiddenError } = require("@strapi/utils").errors;
const authMiddleware = require("./authMiddleware");

const forbiddenFields = [
  "role",
  "roles",
  "blocked",
  "confirmed",
  "confirmationToken",
  "resetPasswordToken",
  "provider",
  "password",
  "isActive",
  "emailConfirmed",
  "createdAt",
  "updatedAt",
  "id",
  "uid",
  "type",
];

const parsePayload = (body) => {
  if (!body || typeof body !== "object") {
    return null;
  }

  if (body.data !== undefined) {
    if (typeof body.data === "string") {
      try {
        const parsed = JSON.parse(body.data);
        return typeof parsed === "object" && parsed !== null ? parsed : null;
      } catch {
        return null;
      }
    }

    if (typeof body.data === "object" && body.data !== null) {
      return body.data;
    }
  }

  return body;
};

module.exports = async (policyContext, config, { strapi }) => {
  await authMiddleware(policyContext, config, { strapi });

  const method = String(policyContext.request.method || "").toUpperCase();
  if (!["POST", "PUT", "PATCH"].includes(method)) {
    return true;
  }

  const payload = parsePayload(policyContext.request.body);
  if (!payload || typeof payload !== "object") {
    return true;
  }

  const forbiddenUsed = Object.keys(payload).filter((key) =>
    forbiddenFields.includes(key)
  );

  if (forbiddenUsed.length > 0) {
    throw new ForbiddenError(
      `Modification des champs sensibles interdite : ${forbiddenUsed.join(", ")}`
    );
  }

  return true;
};
