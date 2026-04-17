"use strict";

const etudiantService = require("../services/etudiant");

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
  async register(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await etudiantService.registerEtudiant(data);

      ctx.body = {
        message: "Compte étudiant créé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur register etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la création du compte étudiant"
      );
    }
  },

  async login(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await etudiantService.loginEtudiant(data);

      ctx.body = {
        message: "Connexion réussie",
        ...result,
      };
    } catch (err) {
      strapi.log.error("Erreur login etudiant", err);
      ctx.badRequest(err.message || "Erreur lors de la connexion étudiant");
    }
  },

  async getMyProfile(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await etudiantService.getByUser(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur getMyProfile etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la récupération du profil étudiant"
      );
    }
  },

  async updateMyProfile(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await etudiantService.updateByUser(user.id, data);

      ctx.body = {
        message: "Profil étudiant mis à jour",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur updateMyProfile etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la mise à jour du profil étudiant"
      );
    }
  },

  async updateMyPhoto(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const files = getRequestFiles(ctx);
      const result = await etudiantService.updateMyPhoto(user.id, files);

      ctx.body = {
        message: "Photo de profil mise à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur updateMyPhoto etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la mise à jour de la photo"
      );
    }
  },

  async deleteMyPhoto(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await etudiantService.deleteMyPhoto(user.id);

      ctx.body = {
        message: "Photo de profil supprimée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur deleteMyPhoto etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la suppression de la photo"
      );
    }
  },

  async find(ctx) {
    try {
      const result = await etudiantService.findAllEtudiants();
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur find etudiants", err);
      ctx.badRequest(
        err.message || "Erreur lors de la récupération des étudiants"
      );
    }
  },

  async findOne(ctx) {
    try {
      const { id } = ctx.params;
      const result = await etudiantService.findOneEtudiant(id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur findOne etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la récupération de l'étudiant"
      );
    }
  },

  async create(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await etudiantService.createEtudiant(data);

      ctx.body = {
        message: "Étudiant créé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur create etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la création de l'étudiant"
      );
    }
  },

  async update(ctx) {
    try {
      const { id } = ctx.params;
      const data = parseRequestData(ctx);
      const result = await etudiantService.updateEtudiant(id, data);

      ctx.body = {
        message: "Étudiant mis à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur update etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la mise à jour de l'étudiant"
      );
    }
  },

  async delete(ctx) {
    try {
      const { id } = ctx.params;
      const result = await etudiantService.deleteEtudiant(id);

      ctx.body = {
        message: "Étudiant supprimé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur delete etudiant", err);
      ctx.badRequest(
        err.message || "Erreur lors de la suppression de l'étudiant"
      );
    }
  },
};
