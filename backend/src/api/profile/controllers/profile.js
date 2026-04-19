"use strict";

const fs = require("fs/promises");
const path = require("path");

const profileService = require("../services/profile");
const AVATAR_DEBUG_LOG = path.join(strapi.dirs.app.root, "avatar-debug.log");

const parseRequestData = (ctx) => {
  try {
    const body = ctx.request.body || {};

    if (body?.data !== undefined) {
      if (typeof body.data === "string") {
        return JSON.parse(body.data);
      }

      if (typeof body.data === "object" && body.data !== null) {
        return body.data;
      }
    }

    return body;
  } catch (error) {
    throw new Error("Champ data invalide, JSON attendu");
  }
};

const getRequestFiles = (ctx) => {
  return ctx.request.files || ctx.request.body?.files || null;
};

module.exports = {
  async me(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await profileService.getMe(user.id);

      ctx.body = {
        message: "Profil récupéré avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.me", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du profil");
    }
  },

  async create(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const files = getRequestFiles(ctx);

      const result = await profileService.createProfile(user.id, data, files);

      ctx.body = {
        message: "Profil créé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.create", err);
      ctx.badRequest(err.message || "Erreur lors de la création du profil");
    }
  },

  async updateMe(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);

      const result = await profileService.updateMe(user.id, data);

      ctx.body = {
        message: "Profil mis à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.updateMe", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour du profil");
    }
  },

  async deleteMe(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await profileService.deleteMe(user.id);

      ctx.body = {
        message: "Profil supprimé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.deleteMe", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression du profil");
    }
  },

  async updateAvatar(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const files = getRequestFiles(ctx);
      const result = await profileService.updateAvatar(user.id, files);

      ctx.body = {
        message: "Avatar mis à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.updateAvatar", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour de l'avatar");
    }
  },

  async updateAvatarBase64(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await profileService.updateAvatarFromBase64(user.id, data);

      ctx.body = {
        message: "Avatar mis à jour avec succès",
        data: result,
      };
    } catch (err) {
      try {
        await fs.appendFile(
          AVATAR_DEBUG_LOG,
          `[${new Date().toISOString()}] controller.updateAvatarBase64.error ${JSON.stringify({
            message: err?.message,
            stack: err?.stack,
          })}\n`,
          "utf8"
        );
      } catch (_) {}
      strapi.log.error("Erreur profile.updateAvatarBase64", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour de l'avatar");
    }
  },

  async deleteAvatar(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await profileService.deleteAvatar(user.id);

      ctx.body = {
        message: "Avatar supprimé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.deleteAvatar", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression de l'avatar");
    }
  },

  async getPreferences(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await profileService.getPreferences(user.id);

      ctx.body = {
        message: "Préférences récupérées avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.getPreferences", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des préférences");
    }
  },

  async updatePreferences(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await profileService.updatePreferences(user.id, data);

      ctx.body = {
        message: "Préférences mises à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.updatePreferences", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour des préférences");
    }
  },

  async publicProfile(ctx) {
    try {
      const profileId = ctx.params.id;
      const profileType = ctx.query.type;
      const result = await profileService.getPublicProfile(profileId, profileType);

      ctx.body = {
        message: "Profil public récupéré avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.publicProfile", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du profil public");
    }
  },

  async publicProfileByUser(ctx) {
    try {
      const userId = ctx.params.userId;
      const profileType = ctx.query.type;
      const result = await profileService.getPublicProfileByUserId(userId, profileType);

      ctx.body = {
        message: "Profil public récupéré avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur profile.publicProfileByUser", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du profil public");
    }
  },
};
