"use strict";

const fs = require("fs");
const path = require("path");
const authService = require("../services/auth");

const CONTROLLER_LOG = path.join(__dirname, "authController.log");
function controllerDebug(message, data) {
  try {
    fs.appendFileSync(CONTROLLER_LOG, `${new Date().toISOString()} ${message} ${JSON.stringify(data)}\n`);
  } catch (err) {
    // ignore
  }
}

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

module.exports = {
  async login(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await authService.loginUser(data);

      ctx.body = {
        message: "Connexion réussie",
        ...result,
      };
    } catch (err) {
      strapi.log.error("Erreur login", err);
      ctx.badRequest(err.message || "Erreur lors de la connexion");
    }
  },

  async logout(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await authService.logoutUser(user.id);
      ctx.body = result;
    } catch (err) {
      strapi.log.error("Erreur logout", err);
      ctx.badRequest(err.message || "Erreur lors de la déconnexion");
    }
  },

  async forgotPassword(ctx) {
    try {
      const data = parseRequestData(ctx);
      const email = data.email || data.identifier;

      if (!email) {
        return ctx.badRequest("Email requis");
      }

      const result = await authService.forgotPassword(email);

      ctx.body = {
        message: result.message || "Email de réinitialisation envoyé",
      };
    } catch (err) {
      strapi.log.error("Erreur forgotPassword", err);
      ctx.badRequest(
        err.message || "Erreur lors de l'envoi de l'email de réinitialisation"
      );
    }
  },

  async resetPassword(ctx) {
    try {
      const data = parseRequestData(ctx);
      const { email, code, password } = data;

      if (!email || !code || !password) {
        return ctx.badRequest("email, code et password sont requis");
      }

      const result = await authService.resetPassword(email, code, password);

      ctx.body = {
        message: result.message || "Mot de passe réinitialisé",
      };
    } catch (err) {
      strapi.log.error("Erreur resetPassword", err);
      ctx.badRequest(
        err.message || "Erreur lors de la réinitialisation du mot de passe"
      );
    }
  },

  async verifyResetCode(ctx) {
    try {
      const data = parseRequestData(ctx);
      const { email, code } = data;

      if (!email || !code) {
        return ctx.badRequest("email et code sont requis");
      }

      const result = await authService.verifyResetCode(email, code);

      ctx.body = {
        message: result.message || "Code vérifié",
      };
    } catch (err) {
      strapi.log.error("Erreur verifyResetCode", err);
      ctx.badRequest(
        err.message || "Erreur lors de la vérification du code"
      );
    }
  },

  async changePassword(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const { oldPassword, newPassword } = data;

      if (!oldPassword || !newPassword) {
        return ctx.badRequest("oldPassword et newPassword sont requis");
      }

      const result = await authService.changePassword(
        user.id,
        oldPassword,
        newPassword
      );

      ctx.body = {
        message: result.message || "Mot de passe modifié",
      };
    } catch (err) {
      strapi.log.error("Erreur changePassword", err);
      ctx.badRequest(
        err.message || "Erreur lors du changement de mot de passe"
      );
    }
  },

  async me(ctx) {
    controllerDebug('me-called', { headers: ctx.request.header, stateUser: ctx.state.user });
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await authService.getMe(user.id);

      ctx.body = result;
    } catch (err) {
      strapi.log.error("Erreur me", err);
      ctx.badRequest(
        err.message || "Erreur lors de la récupération du profil"
      );
    }
  },

  async updateProfile(ctx) {
    try {
      const user = ctx.state.user;

      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await authService.updateProfile(user.id, data);

      ctx.body = {
        message: "Profil mis à jour avec succès",
        ...result,
      };
    } catch (err) {
      strapi.log.error("Erreur updateProfile", err);
      ctx.badRequest(
        err.message || "Erreur lors de la mise à jour du profil"
      );
    }
  },
};
