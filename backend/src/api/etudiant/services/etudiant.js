"use strict";

const { sendEmail } = require("../../../utils/email");

const ETUDIANT_POPULATE = ["user"];

const getPhotoInputFromFiles = (files) => {
  if (!files) return null;

  return (
    files.photo ||
    files.photoProfil ||
    files.avatar ||
    files["files.photo"] ||
    files["files.photoProfil"] ||
    files["files.avatar"] ||
    files?.files?.photo ||
    files?.files?.photoProfil ||
    files?.files?.avatar ||
    null
  );
};

const normalizeFiles = (input) => {
  if (!input) return [];
  return Array.isArray(input) ? input : [input];
};

module.exports = {
  async registerEtudiant(data) {
    const {
      username,
      email,
      password,
      nom,
      prenom,
      phone,
      address,
      budget,
      preferences,
      duration,
    } = data || {};

    if (!username || !email || !password) {
      throw new Error("username, email et password sont obligatoires");
    }

    const normalizedEmail = email.toLowerCase().trim();
    const normalizedUsername = username.trim();

    const existingUserByEmail = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { email: normalizedEmail },
      });

    if (existingUserByEmail) {
      throw new Error("Cet email est déjà utilisé");
    }

    const existingUserByUsername = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { username: normalizedUsername },
      });

    if (existingUserByUsername) {
      throw new Error("Ce username est déjà utilisé");
    }

    const studentRole = await strapi.db
      .query("plugin::users-permissions.role")
      .findOne({
        where: { type: "authenticated" },
      });

    if (!studentRole) {
      throw new Error("Le rôle 'authenticated' n'existe pas");
    }

    const newUser = await strapi.plugins["users-permissions"].services.user.add({
      username: normalizedUsername,
      email: normalizedEmail,
      password,
      role: studentRole.id,
      confirmed: true,
      blocked: false,
      user_role: "student",
    });

    try {
      const etudiant = await strapi.entityService.create(
        "api::etudiant.etudiant",
        {
          data: {
            nom: nom || null,
            prenom: prenom || null,
            phone: phone || null,
            address: address || null,
            budget: budget ?? null,
            preferences: preferences || null,
            duration: duration || null,
            user: newUser.id,
          },
          populate: ETUDIANT_POPULATE,
        }
      );

      try {
        await sendEmail(
          newUser.email,
          "Bienvenue sur la plateforme",
          `Bienvenue ${nom || ""} ${prenom || ""}, votre compte étudiant a été créé avec succès.`,
          `
            <h2>Bienvenue ${nom || ""} ${prenom || ""}</h2>
            <p>Votre compte étudiant a été créé avec succès.</p>
            <p>Vous pouvez maintenant vous connecter.</p>
          `
        );
      } catch (emailError) {
        strapi.log.error("Erreur envoi email étudiant", emailError);
      }

      return etudiant;
    } catch (err) {
      strapi.log.error("Erreur création profil étudiant", err);

      await strapi.db.query("plugin::users-permissions.user").delete({
        where: { id: newUser.id },
      });

      throw new Error("Erreur lors de la création du profil étudiant");
    }
  },

  async loginEtudiant(data) {
    const { email, password } = data || {};

    if (!email || !password) {
      throw new Error("email et password sont requis");
    }

    const normalizedEmail = email.toLowerCase().trim();

    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { email: normalizedEmail },
        populate: ["role"],
      });

    if (!user) {
      throw new Error("Identifiants invalides");
    }

    const validPassword =
      await strapi.plugins["users-permissions"].services.user.validatePassword(
        password,
        user.password
      );

    if (!validPassword) {
      throw new Error("Identifiants invalides");
    }

    if (user.blocked) {
      throw new Error("Ce compte est bloqué");
    }

    if (user.confirmed === false) {
      throw new Error("Ce compte n'est pas confirmé");
    }

    if (user.user_role !== "student") {
      throw new Error("Accès refusé : ce compte n'est pas un étudiant");
    }

    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: user.id },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
    }

    const jwt = strapi.plugins["users-permissions"].services.jwt.issue({
      id: user.id,
    });

    return {
      jwt,
      user: {
        id: user.id,
        username: user.username,
        email: user.email,
        user_role: user.user_role,
      },
      etudiant,
    };
  },

  async getByUser(userId) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: Number(userId) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
    }

    return etudiant;
  },

  async updateByUser(userId, data) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: Number(userId) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
    }

    const allowedData = {
      nom: data?.nom ?? etudiant.nom,
      prenom: data?.prenom ?? etudiant.prenom,
      phone: data?.phone ?? etudiant.phone,
      address: data?.address ?? etudiant.address,
      budget: data?.budget ?? etudiant.budget,
      preferences: data?.preferences ?? etudiant.preferences,
      duration: data?.duration ?? etudiant.duration,
    };

    return await strapi.entityService.update(
      "api::etudiant.etudiant",
      etudiant.id,
      {
        data: allowedData,
        populate: ETUDIANT_POPULATE,
      }
    );
  },

  async updateMyPhoto(userId, files = null) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: Number(userId) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
    }

    const photoInput = getPhotoInputFromFiles(files);
    const photoFiles = normalizeFiles(photoInput);

    if (!photoFiles.length) {
      throw new Error("Aucune image envoyée");
    }

    await strapi.plugin("upload").service("upload").upload({
      data: {
        refId: etudiant.id,
        ref: "api::etudiant.etudiant",
        field: "photo",
      },
      files: [photoFiles[0]],
    });

    return await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: etudiant.id },
      populate: ETUDIANT_POPULATE,
    });
  },

  async deleteMyPhoto(userId) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: Number(userId) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
    }

    return await strapi.entityService.update(
      "api::etudiant.etudiant",
      etudiant.id,
      {
        data: {
          photo: null,
        },
        populate: ETUDIANT_POPULATE,
      }
    );
  },

  async findAllEtudiants() {
    return await strapi.db.query("api::etudiant.etudiant").findMany({
      populate: ETUDIANT_POPULATE,
    });
  },

  async findOneEtudiant(id) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: Number(id) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Étudiant introuvable");
    }

    return etudiant;
  },

  async createEtudiant(data) {
    const payload = {
      nom: data?.nom || null,
      prenom: data?.prenom || null,
      phone: data?.phone || null,
      address: data?.address || null,
      budget: data?.budget ?? null,
      preferences: data?.preferences || null,
      duration: data?.duration || null,
      user: data?.user ?? null,
    };

    return await strapi.entityService.create("api::etudiant.etudiant", {
      data: payload,
      populate: ETUDIANT_POPULATE,
    });
  },

  async updateEtudiant(id, data) {
    const etudiantId = Number(id);

    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: etudiantId },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Étudiant introuvable");
    }

    const allowedData = {
      nom: data?.nom ?? etudiant.nom,
      prenom: data?.prenom ?? etudiant.prenom,
      phone: data?.phone ?? etudiant.phone,
      address: data?.address ?? etudiant.address,
      budget: data?.budget ?? etudiant.budget,
      preferences: data?.preferences ?? etudiant.preferences,
      duration: data?.duration ?? etudiant.duration,
      user: data?.user ?? etudiant.user?.id ?? etudiant.user,
    };

    return await strapi.entityService.update(
      "api::etudiant.etudiant",
      etudiantId,
      {
        data: allowedData,
        populate: ETUDIANT_POPULATE,
      }
    );
  },

  async deleteEtudiant(id) {
    const etudiantId = Number(id);

    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: etudiantId },
      populate: ["user"],
    });

    if (!etudiant) {
      throw new Error("Étudiant introuvable");
    }

    const deletedEtudiant = await strapi.entityService.delete(
      "api::etudiant.etudiant",
      etudiantId
    );

    if (etudiant.user) {
      await strapi.db.query("plugin::users-permissions.user").delete({
        where: { id: etudiant.user.id || etudiant.user },
      });
    }

    return deletedEtudiant;
  },
};