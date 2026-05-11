"use strict";

const { validatePasswordOrThrow } = require("./utils/password-policy");

module.exports = {
  async bootstrap({ strapi }) {
    try {
      const inferUniversityCategory = (name = "") => {
        const normalized = String(name).toLowerCase();
        if (
          normalized.includes("prive") ||
          normalized.includes("privé") ||
          normalized.includes("esprit") ||
          normalized.includes("sesame") ||
          normalized.includes("honoris") ||
          normalized.includes("tek-up") ||
          normalized.includes("iit") ||
          normalized.includes("medtech") ||
          normalized.includes("centrale")
        ) {
          return "private_faculty";
        }
        if (
          normalized.includes("faculte") ||
          normalized.includes("faculté") ||
          normalized.includes("ecole") ||
          normalized.includes("école") ||
          normalized.includes("institut")
        ) {
          return "faculty";
        }
        return "university";
      };

      const universities = [
        { name: "ISI Kef", city: "Kef", latitude: 36.1781, longitude: 8.7049 },
        { name: "Université de Jendouba", city: "Jendouba", latitude: 36.5006, longitude: 8.7803 },
        { name: "Faculté des Sciences de Jendouba", city: "Jendouba", latitude: 36.5034, longitude: 8.7762 },
        { name: "Institut Supérieur des Études Technologiques de Jendouba", city: "Jendouba", latitude: 36.5012, longitude: 8.7791 },
        { name: "Université de Tunis", city: "Tunis", latitude: 36.8095, longitude: 10.1332 },
        { name: "Université de Carthage", city: "Tunis", latitude: 36.8580, longitude: 10.3320 },
        { name: "Université de la Manouba", city: "Manouba", latitude: 36.8100, longitude: 10.0600 },
        { name: "Université de Sfax", city: "Sfax", latitude: 34.7381, longitude: 10.7603 },
        { name: "Université de Sousse", city: "Sousse", latitude: 35.8279, longitude: 10.6369 },
        { name: "Université de Monastir", city: "Monastir", latitude: 35.7779, longitude: 10.8262 },
        { name: "Université de Kairouan", city: "Kairouan", latitude: 35.6781, longitude: 10.0963 },
        { name: "Université de Gafsa", city: "Gafsa", latitude: 34.4250, longitude: 8.7842 },
        { name: "Université de Gabès", city: "Gabès", latitude: 33.8840, longitude: 10.0982 },
        { name: "ENIT", city: "Tunis", latitude: 36.8090, longitude: 10.1405 },
        { name: "INSAT", city: "Ariana", latitude: 36.8663, longitude: 10.1888 },
        { name: "IHEC Carthage", city: "Tunis", latitude: 36.8539, longitude: 10.3234 },
        { name: "ISG Tunis", city: "Tunis", latitude: 36.8007, longitude: 10.1800 },
        { name: "ISSAT Sousse", city: "Sousse", latitude: 35.8258, longitude: 10.6076 },
        { name: "ISET Nabeul", city: "Nabeul", latitude: 36.4558, longitude: 10.7376 },
        { name: "ISET Bizerte", city: "Bizerte", latitude: 37.2833, longitude: 9.8667 },
        { name: "ISET Kef", city: "Kef", latitude: 36.1746, longitude: 8.7096 },
        { name: "Faculté des Lettres et Sciences Humaines de Sousse", city: "Sousse", latitude: 35.8368, longitude: 10.5980 },
        { name: "Faculté de Médecine de Tunis", city: "Tunis", latitude: 36.8065, longitude: 10.1808 },
        { name: "Faculté des Sciences de Tunis", city: "Tunis", latitude: 36.8072, longitude: 10.1366 },
        { name: "Faculté de Droit et des Sciences Politiques de Tunis", city: "Tunis", latitude: 36.8068, longitude: 10.1688 },
        { name: "Faculté de Médecine de Sfax", city: "Sfax", latitude: 34.7384, longitude: 10.7598 },
        { name: "Faculté de Médecine de Monastir", city: "Monastir", latitude: 35.7642, longitude: 10.8289 },
        { name: "Faculté de Médecine de Sousse", city: "Sousse", latitude: 35.8314, longitude: 10.6406 },
        { name: "Faculté des Sciences Économiques et de Gestion de Sfax", city: "Sfax", latitude: 34.7440, longitude: 10.7601 },
        { name: "Faculté des Sciences Économiques et de Gestion de Nabeul", city: "Nabeul", latitude: 36.4549, longitude: 10.7356 },
        { name: "Faculté de Droit de Sfax", city: "Sfax", latitude: 34.7418, longitude: 10.7610 },
        { name: "École Nationale d'Ingénieurs de Sfax", city: "Sfax", latitude: 34.7429, longitude: 10.7584 },
        { name: "École Nationale d'Ingénieurs de Monastir", city: "Monastir", latitude: 35.7659, longitude: 10.8254 },
        { name: "École Nationale d'Ingénieurs de Gabès", city: "Gabès", latitude: 33.8768, longitude: 10.1008 },
        { name: "École Nationale d'Ingénieurs de Bizerte", city: "Bizerte", latitude: 37.2746, longitude: 9.8730 },
        { name: "ISET Sousse", city: "Sousse", latitude: 35.8394, longitude: 10.6079 },
        { name: "ISET Kairouan", city: "Kairouan", latitude: 35.6786, longitude: 10.0972 },
        { name: "ISET Gafsa", city: "Gafsa", latitude: 34.4278, longitude: 8.7828 },
        { name: "ISET Gabès", city: "Gabès", latitude: 33.8831, longitude: 10.1034 },
        { name: "ISET Tozeur", city: "Tozeur", latitude: 33.9197, longitude: 8.1335 },
        { name: "ISET Djerba", city: "Médenine", latitude: 33.8076, longitude: 10.8451 },
        { name: "Institut Supérieur de Gestion de Sousse", city: "Sousse", latitude: 35.8288, longitude: 10.6087 },
        { name: "Institut Supérieur de Gestion de Gabès", city: "Gabès", latitude: 33.8878, longitude: 10.1030 },
        { name: "Institut Supérieur de Gestion de Bizerte", city: "Bizerte", latitude: 37.2740, longitude: 9.8752 },
        { name: "Université de Kasserine", city: "Kasserine", latitude: 35.1676, longitude: 8.8365 },
        { name: "Université de Tozeur", city: "Tozeur", latitude: 33.9247, longitude: 8.1332 },
        { name: "Université de Tataouine", city: "Tataouine", latitude: 32.9297, longitude: 10.4518 },
        { name: "Université de Siliana", city: "Siliana", latitude: 36.0849, longitude: 9.3700 },
        { name: "Université de Béja", city: "Béja", latitude: 36.7294, longitude: 9.1817 },
        { name: "Université de Mahdia", city: "Mahdia", latitude: 35.5065, longitude: 11.0622 },
        { name: "Université de Nabeul", city: "Nabeul", latitude: 36.4560, longitude: 10.7378 },
        { name: "Université de Bizerte", city: "Bizerte", latitude: 37.2744, longitude: 9.8739 },
        { name: "Université de Médenine", city: "Médenine", latitude: 33.3546, longitude: 10.5055 },
        { name: "Université de Sidi Bouzid", city: "Sidi Bouzid", latitude: 35.0380, longitude: 9.4849 },
        { name: "Université de Kébili", city: "Kébili", latitude: 33.7051, longitude: 8.9690 },
        { name: "ESPRIT (Privée)", city: "Ariana", latitude: 36.9000, longitude: 10.1890 },
        { name: "Université Centrale (Privée)", city: "Tunis", latitude: 36.7990, longitude: 10.1800 },
        { name: "Université Libre de Tunis (Privée)", city: "Tunis", latitude: 36.8060, longitude: 10.1650 },
        { name: "MEDTECH (Privée)", city: "Ariana", latitude: 36.9010, longitude: 10.1880 },
        { name: "SESAME University (Privée)", city: "Tunis", latitude: 36.8518, longitude: 10.2764 },
        { name: "SMU - South Mediterranean University (Privée)", city: "Tunis", latitude: 36.8444, longitude: 10.2688 },
        { name: "Tek-up University (Privée)", city: "Ariana", latitude: 36.8940, longitude: 10.1939 },
        { name: "IIT - Institut International de Technologie (Privée)", city: "Sfax", latitude: 34.7409, longitude: 10.7476 },
        { name: "UPSAT (Privée)", city: "Tunis", latitude: 36.8096, longitude: 10.1705 },
      ];

      for (const item of universities) {
        const payload = {
          ...item,
          category: item.category || inferUniversityCategory(item.name),
        };
        const existing = await strapi.db
          .query("api::university.university")
          .findOne({ where: { name: item.name } });
        if (!existing) {
          await strapi.entityService.create("api::university.university", {
            data: payload,
          });
        } else if (!existing.category) {
          await strapi.entityService.update("api::university.university", existing.id, {
            data: { category: payload.category },
          });
        }
      }
      strapi.log.info("Seed universities vérifié.");
    } catch (seedError) {
      strapi.log.error("Erreur seed universities", seedError);
    }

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
