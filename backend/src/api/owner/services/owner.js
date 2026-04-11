"use strict";

const { sendEmail } = require("../../../utils/email");

const OWNER_POPULATE = ["user", "main_image", "logements"];

const normalizeMediaFields = (data = {}) => {
  const normalized = { ...data };

  if (
    normalized.main_image !== undefined &&
    normalized.main_image !== null &&
    normalized.main_image !== ""
  ) {
    normalized.main_image = Number(normalized.main_image);
  } else if (normalized.main_image === "") {
    normalized.main_image = null;
  }

  return normalized;
};

const getPhotoInputFromFiles = (files) => {
  if (!files) return null;

  return (
    files.main_image ||
    files.photo ||
    files.photoProfil ||
    files["files.main_image"] ||
    files["files.photo"] ||
    files["files.photoProfil"] ||
    files?.files?.main_image ||
    files?.files?.photo ||
    files?.files?.photoProfil ||
    null
  );
};

const normalizeFiles = (input) => {
  if (!input) return [];
  return Array.isArray(input) ? input : [input];
};

const extractMediaId = (media) => {
  if (!media) return null;

  if (Array.isArray(media)) {
    return media.length ? media[0]?.id || null : null;
  }

  return media.id || null;
};

const safeDeleteUploadFile = async (fileId) => {
  if (!fileId) return;

  try {
    await strapi.plugin("upload").service("upload").remove({ id: fileId });
  } catch (error) {
    strapi.log.error("Erreur suppression ancien fichier upload", error);
  }
};

module.exports = {
  async find() {
    return await strapi.db.query("api::owner.owner").findMany({
      populate: OWNER_POPULATE,
    });
  },

  async findOne(id) {
    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { id: Number(id) },
      populate: OWNER_POPULATE,
    });

    if (!owner) {
      throw new Error("Owner introuvable");
    }

    return owner;
  },

  async create(data) {
    const normalizedData = normalizeMediaFields(data);
    const {
      username,
      email,
      password,
      phone,
      address,
      verified,
      agencyName,
      description,
      main_image,
    } = normalizedData;

    if (!email || !password) {
      throw new Error("email et password sont requis");
    }

    const normalizedEmail = email.toLowerCase().trim();

    const existingEmail = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { email: normalizedEmail },
      });

    if (existingEmail) {
      throw new Error("Email déjà existant");
    }

    const role = await strapi.db
      .query("plugin::users-permissions.role")
      .findOne({
        where: { type: "authenticated" },
      });

    if (!role) {
      throw new Error("Rôle authenticated introuvable");
    }

    const baseUsername =
      username && username.trim()
        ? username.trim()
        : normalizedEmail.split("@")[0];

    let generatedUsername = `${baseUsername}_${Date.now()}`;

    let usernameExists = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { username: generatedUsername },
      });

    while (usernameExists) {
      generatedUsername = `${baseUsername}_${Date.now()}_${Math.floor(
        Math.random() * 10000
      )}`;

      usernameExists = await strapi.db
        .query("plugin::users-permissions.user")
        .findOne({
          where: { username: generatedUsername },
        });
    }

    const user = await strapi.plugins["users-permissions"].services.user.add({
      username: generatedUsername,
      email: normalizedEmail,
      password,
      role: role.id,
      confirmed: true,
      blocked: false,
      user_role: "owner",
    });

    try {
      const owner = await strapi.entityService.create("api::owner.owner", {
        data: {
          address: address || null,
          phone: phone || null,
          verified: verified ?? false,
          agencyName: agencyName || null,
          description: description || null,
          user: user.id,
          main_image: main_image ?? null,
        },
        populate: OWNER_POPULATE,
      });

      try {
        await sendEmail(
          user.email,
          "Bienvenue sur la plateforme",
          `Bienvenue ${agencyName || generatedUsername}, votre compte owner a été créé avec succès.`,
          `
            <h2>Bienvenue ${agencyName || generatedUsername}</h2>
            <p>Votre compte owner a été créé avec succès.</p>
            <p>Vous pouvez maintenant vous connecter.</p>
          `
        );
      } catch (emailError) {
        strapi.log.error("Erreur envoi email owner", emailError);
      }

      return owner;
    } catch (err) {
      await strapi.db.query("plugin::users-permissions.user").delete({
        where: { id: user.id },
      });

      throw new Error("Erreur création profil owner");
    }
  },

  async login(data) {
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

    if (user.user_role !== "owner") {
      throw new Error("Accès refusé : ce compte n'est pas un owner");
    }

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { user: user.id },
      populate: OWNER_POPULATE,
    });

    if (!owner) {
      throw new Error("Profil owner introuvable");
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
      owner,
    };
  },

  async update(id, data) {
    const ownerId = Number(id);
    const normalizedData = normalizeMediaFields(data);

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { id: ownerId },
      populate: ["user", "main_image"],
    });

    if (!owner) {
      throw new Error("Owner introuvable");
    }

    const {
      username,
      email,
      phone,
      address,
      verified,
      agencyName,
      description,
      main_image,
    } = normalizedData;

    if (owner.user && email && email.toLowerCase().trim() !== owner.user.email) {
      const existingEmail = await strapi.db
        .query("plugin::users-permissions.user")
        .findOne({
          where: { email: email.toLowerCase().trim() },
        });

      if (existingEmail && existingEmail.id !== owner.user.id) {
        throw new Error("Email déjà utilisé");
      }
    }

    if (owner.user) {
      await strapi.db.query("plugin::users-permissions.user").update({
        where: { id: owner.user.id },
        data: {
          username: username || owner.user.username,
          email: email ? email.toLowerCase().trim() : owner.user.email,
        },
      });
    }

    const ownerData = {
      phone: phone ?? owner.phone,
      address: address ?? owner.address,
      verified: verified ?? owner.verified,
      agencyName: agencyName ?? owner.agencyName,
      description: description ?? owner.description,
    };

    if (main_image !== undefined) {
      ownerData.main_image = main_image;
    }

    return await strapi.entityService.update("api::owner.owner", ownerId, {
      data: ownerData,
      populate: OWNER_POPULATE,
    });
  },

  async delete(id) {
    const ownerId = Number(id);

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { id: ownerId },
      populate: ["user"],
    });

    if (!owner) {
      throw new Error("Owner introuvable");
    }

    const deletedOwner = await strapi.entityService.delete(
      "api::owner.owner",
      ownerId
    );

    if (owner.user) {
      await strapi.db.query("plugin::users-permissions.user").delete({
        where: { id: owner.user.id },
      });
    }

    return deletedOwner;
  },

  async getMyProfile(userId) {
    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { user: Number(userId) },
      populate: OWNER_POPULATE,
    });

    if (!owner) {
      throw new Error("Profil owner introuvable");
    }

    return owner;
  },

  async updateMyProfile(userId, data) {
    const normalizedData = normalizeMediaFields(data);

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { user: Number(userId) },
      populate: ["main_image"],
    });

    if (!owner) {
      throw new Error("Profil owner introuvable");
    }

    const allowedData = {
      phone: normalizedData.phone ?? owner.phone,
      address: normalizedData.address ?? owner.address,
      agencyName: normalizedData.agencyName ?? owner.agencyName,
      description: normalizedData.description ?? owner.description,
      verified: normalizedData.verified ?? owner.verified,
    };

    if (normalizedData.main_image !== undefined) {
      allowedData.main_image = normalizedData.main_image;
    }

    return await strapi.entityService.update("api::owner.owner", owner.id, {
      data: allowedData,
      populate: OWNER_POPULATE,
    });
  },

  async updateMyPhoto(userId, files = null) {
    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { user: Number(userId) },
      populate: OWNER_POPULATE,
    });

    if (!owner) {
      throw new Error("Profil owner introuvable");
    }

    const oldFileId = extractMediaId(owner.main_image);

    const photoInput = getPhotoInputFromFiles(files);
    const photoFiles = normalizeFiles(photoInput);

    if (!photoFiles.length) {
      throw new Error("Aucune image envoyée");
    }

    await strapi.plugin("upload").service("upload").upload({
      data: {
        refId: owner.id,
        ref: "api::owner.owner",
        field: "main_image",
      },
      files: [photoFiles[0]],
    });

    const updatedOwner = await strapi.db.query("api::owner.owner").findOne({
      where: { id: owner.id },
      populate: OWNER_POPULATE,
    });

    const newFileId = extractMediaId(updatedOwner.main_image);

    if (oldFileId && newFileId && oldFileId !== newFileId) {
      await safeDeleteUploadFile(oldFileId);
    }

    return updatedOwner;
  },

  async deleteMyPhoto(userId) {
    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { user: Number(userId) },
      populate: OWNER_POPULATE,
    });

    if (!owner) {
      throw new Error("Profil owner introuvable");
    }

    const oldFileId = extractMediaId(owner.main_image);

    if (!oldFileId) {
      throw new Error("Aucune photo de profil à supprimer");
    }

    await strapi.entityService.update("api::owner.owner", owner.id, {
      data: {
        main_image: null,
      },
      populate: OWNER_POPULATE,
    });

    await safeDeleteUploadFile(oldFileId);

    return await strapi.db.query("api::owner.owner").findOne({
      where: { id: owner.id },
      populate: OWNER_POPULATE,
    });
  },
};