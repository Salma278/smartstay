"use strict";

const { validatePasswordOrThrow } = require("./utils/password-policy");

module.exports = {
  async bootstrap({ strapi }) {
    try {
      const adminEmail = (process.env.ADMIN_EMAIL || "").trim().toLowerCase();
      const adminPassword = (process.env.ADMIN_PASSWORD || "").trim();
      const adminRoleRaw = String(process.env.ADMIN_ROLE || "super_admin").trim().toLowerCase();
      const adminRole = adminRoleRaw === "admin" ? "admin" : "super_admin";
      const adminZoneRaw = String(process.env.ADMIN_ZONE || "nord").trim().toLowerCase();
      const adminZone = ["nord", "centre", "sud"].includes(adminZoneRaw) ? adminZoneRaw : "nord";
      const shouldResetPassword =
        String(process.env.ADMIN_RESET_PASSWORD_ON_BOOT || "false").toLowerCase() === "true";

      if (!adminEmail || !adminPassword) {
        strapi.log.warn(
          "Bootstrap admin ignoré: ADMIN_EMAIL et ADMIN_PASSWORD doivent être définis."
        );
        return;
      }

      const normalizedAdminPassword = validatePasswordOrThrow(adminPassword);

      const existingAdmin = await strapi.db
        .query("plugin::users-permissions.user")
        .findOne({
          where: { email: adminEmail.toLowerCase() },
        });

      const authenticatedRole = await strapi.db
        .query("plugin::users-permissions.role")
        .findOne({
          where: { type: "authenticated" },
        });

      if (!authenticatedRole) {
        strapi.log.error("Rôle authenticated introuvable");
        return;
      }

      if (existingAdmin) {
        const updatePayload = {
          username: existingAdmin.username || "admin",
          email: adminEmail,
          confirmed: true,
          blocked: false,
          user_role: adminRole,
          admin_role: adminRole,
          admin_zone: adminRole === "admin" ? adminZone : null,
          admin_status: "active",
          role: authenticatedRole.id,
        };
        if (shouldResetPassword) {
          updatePayload.password = normalizedAdminPassword;
        }

        await strapi.plugins["users-permissions"].services.user.edit(existingAdmin.id, updatePayload);

        strapi.log.info(
          shouldResetPassword
            ? "Compte admin API existant mis à jour (mot de passe réinitialisé)"
            : "Compte admin API existant vérifié/mis à jour (mot de passe inchangé)"
        );
        return;
      }

      const adminUser =
        await strapi.plugins["users-permissions"].services.user.add({
          username: "admin",
          email: adminEmail,
          password: normalizedAdminPassword,
          role: authenticatedRole.id,
          confirmed: true,
          blocked: false,
          user_role: adminRole,
          admin_role: adminRole,
          admin_zone: adminRole === "admin" ? adminZone : null,
          admin_status: "active",
        });

      strapi.log.info(
        `Compte admin API créé avec succès (id: ${adminUser.id})`
      );
    } catch (error) {
      strapi.log.error("Erreur bootstrap admin API", error);
    }
  },
};
