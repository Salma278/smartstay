"use strict";

const { sendSmartStayEmail } = require("../../../utils/email");
const { ForbiddenError } = require("@strapi/utils").errors;
const { getAdminScope, ensureAdminAccountIsActive } = require("../../../utils/admin-rbac");
const { normalizeZone, deriveZoneFromGeo } = require("../../../utils/admin-zones");
const {
  validatePasswordOrThrow,
} = require("../../../utils/password-policy");

const OWNER_POPULATE = ["user", "main_image", "logements"];

const getAdminScopeOrThrow = (options = {}) => {
  const scope = getAdminScope(options.actorUser || {});
  ensureAdminAccountIsActive(scope);
  return scope;
};

const resolveOwnerZone = (data = {}, fallbackZone = null) =>
  normalizeZone(data?.owner_zone) ||
  normalizeZone(data?.admin_zone) ||
  deriveZoneFromGeo({
    wilaya: data?.wilaya,
    city: data?.city,
    location: data?.address,
  }) ||
  normalizeZone(fallbackZone);

const ensureOwnerZoneAccess = (scope, ownerZone) => {
  if (scope.isSuperAdmin) return true;
  if (!scope.zone) {
    throw new ForbiddenError("Aucune zone administrateur assignée");
  }
  if (!ownerZone || normalizeZone(ownerZone) !== scope.zone) {
    throw new ForbiddenError("Accès interdit hors de votre zone");
  }
  return true;
};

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
  async find(options = {}) {
    const scope = getAdminScopeOrThrow(options);
    const where = scope.isSuperAdmin ? {} : { owner_zone: scope.zone };

    return await strapi.db.query("api::owner.owner").findMany({
      where,
      populate: OWNER_POPULATE,
    });
  },

  async findOne(id, options = {}) {
    const scope = getAdminScopeOrThrow(options);

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { id: Number(id) },
      populate: OWNER_POPULATE,
    });

    if (!owner) {
      throw new Error("Owner introuvable");
    }

    ensureOwnerZoneAccess(scope, owner.owner_zone);

    return owner;
  },

  async create(data, options = {}) {
    const scope = getAdminScopeOrThrow(options);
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
    const normalizedPassword = validatePasswordOrThrow(password);
    const inferredZone = resolveOwnerZone(normalizedData, scope.zone);
    const ownerZone = scope.isSuperAdmin ? inferredZone : scope.zone;

    if (!ownerZone && !scope.isSuperAdmin) {
      throw new Error("Zone owner introuvable. Merci de préciser une adresse/zone valide.");
    }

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
      password: normalizedPassword,
      role: role.id,
      confirmed: true,
      blocked: false,
      user_role: "owner",
    });

    try {
      const owner = await strapi.entityService.create("api::owner.owner", {
        data: {
          address: address || null,
          owner_zone: ownerZone || null,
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
        await sendSmartStayEmail({
          to: user.email,
          subject: "Bienvenue sur SmartStay",
          preheader: "Votre compte propriétaire est actif",
          badge: "Onboarding SmartStay",
          title: "Compte propriétaire créé",
          greeting: `Bonjour ${agencyName || generatedUsername},`,
          intro:
            "Votre compte propriétaire est prêt. Vous pouvez publier et gérer vos logements depuis votre espace SmartStay.",
          highlights: [
            "Profil: Propriétaire",
            `Email: ${user.email}`,
            `Zone: ${ownerZone || "Non définie"}`,
          ],
          note: "Pensez à compléter vos informations et photos pour accélérer les validations.",
          footer: "SmartStay • Gestion immobilière moderne",
        });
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

    const now = new Date();
    await strapi.db.query("plugin::users-permissions.user").update({
      where: { id: Number(user.id) },
      data: {
        is_online: true,
        last_login_at: now,
        last_heartbeat_at: now,
      },
    });
    try {
      await strapi.service("api::presence.presence").heartbeat(user.id);
    } catch (error) {
      strapi.log.warn("Synchronisation présence owner ignorée", error);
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

  async update(id, data, options = {}) {
    const scope = getAdminScopeOrThrow(options);
    const ownerId = Number(id);
    const normalizedData = normalizeMediaFields(data);

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { id: ownerId },
      populate: ["user", "main_image"],
    });

    if (!owner) {
      throw new Error("Owner introuvable");
    }

    ensureOwnerZoneAccess(scope, owner.owner_zone);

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

    const nextOwnerZone = resolveOwnerZone(normalizedData, owner.owner_zone);
    ensureOwnerZoneAccess(scope, nextOwnerZone);

    const ownerData = {
      phone: phone ?? owner.phone,
      address: address ?? owner.address,
      verified: verified ?? owner.verified,
      agencyName: agencyName ?? owner.agencyName,
      description: description ?? owner.description,
      owner_zone: nextOwnerZone,
    };

    if (main_image !== undefined) {
      ownerData.main_image = main_image;
    }

    return await strapi.entityService.update("api::owner.owner", ownerId, {
      data: ownerData,
      populate: OWNER_POPULATE,
    });
  },

  async delete(id, options = {}) {
    const scope = getAdminScopeOrThrow(options);
    const ownerId = Number(id);

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { id: ownerId },
      populate: ["user"],
    });

    if (!owner) {
      throw new Error("Owner introuvable");
    }

    ensureOwnerZoneAccess(scope, owner.owner_zone);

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
