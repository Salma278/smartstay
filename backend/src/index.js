"use strict";

module.exports = {
  async bootstrap({ strapi }) {
    try {
      const adminEmail = "admin@gmail.com";
      const adminPassword = "admin1234";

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
        await strapi.plugins["users-permissions"].services.user.edit(
          existingAdmin.id,
          {
            username: "admin",
            email: adminEmail.toLowerCase(),
            password: adminPassword,
            confirmed: true,
            blocked: false,
            user_role: "admin",
            role: authenticatedRole.id,
          }
        );

        strapi.log.info(
          "Compte admin API déjà existant, mis à jour avec mot de passe réinitialisé"
        );
        return;
      }

      const adminUser =
        await strapi.plugins["users-permissions"].services.user.add({
          username: "admin",
          email: adminEmail.toLowerCase(),
          password: adminPassword,
          role: authenticatedRole.id,
          confirmed: true,
          blocked: false,
          user_role: "admin",
        });

      strapi.log.info(
        `Compte admin API créé avec succès (id: ${adminUser.id})`
      );
    } catch (error) {
      strapi.log.error("Erreur bootstrap admin API", error);
    }
  },
};
