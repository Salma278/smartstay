"use strict";

const adminService = require("../services/admin");

const parseRequestData = (ctx) => {
  const body = ctx.request.body || {};

  if (body?.data !== undefined) {
    return typeof body.data === "string" ? JSON.parse(body.data) : body.data;
  }

  return body;
};

module.exports = {
  async stats(ctx) {
    try {
      const result = await adminService.getStats();
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur admin stats", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des statistiques");
    }
  },

  async dashboard(ctx) {
    try {
      const result = await adminService.getDashboard();
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur admin dashboard", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du dashboard");
    }
  },

  async getUsers(ctx) {
    try {
      const result = await adminService.getUsers(ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur admin getUsers", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des utilisateurs");
    }
  },

  async getUser(ctx) {
    try {
      const result = await adminService.getUser(ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur admin getUser", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération de l'utilisateur");
    }
  },

  async createUser(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await adminService.createUser(data);
      ctx.body = { message: "Utilisateur créé", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin createUser", err);
      ctx.badRequest(err.message || "Erreur lors de la création de l'utilisateur");
    }
  },

  async updateUser(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await adminService.updateUser(ctx.params.id, data);
      ctx.body = { message: "Utilisateur mis à jour", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin updateUser", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour de l'utilisateur");
    }
  },

  async deleteUser(ctx) {
    try {
      const result = await adminService.deleteUser(ctx.params.id);
      ctx.body = { message: "Utilisateur supprimé", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin deleteUser", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression de l'utilisateur");
    }
  },

  async blockUser(ctx) {
    try {
      const data = parseRequestData(ctx);
      const blocked = data?.blocked;
      const targetUserId = ctx.params.id;

      if (blocked === undefined || blocked === null) {
        return ctx.badRequest("Le champ 'blocked' est requis");
      }

      const result = await adminService.setUserBlocked(targetUserId, !!blocked);
      ctx.body = {
        message: `Compte ${blocked ? "bloqué" : "débloqué"} avec succès`,
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur admin blockUser", err);
      ctx.badRequest(err.message || "Erreur lors du blocage/déblocage du compte");
    }
  },

  async verifyOwner(ctx) {
    try {
      const data = parseRequestData(ctx);
      const verified = data?.verified;

      if (verified === undefined || verified === null) {
        return ctx.badRequest("Le champ 'verified' est requis");
      }

      const result = await adminService.verifyOwner(ctx.params.id, !!verified);
      ctx.body = { message: "Propriétaire vérifié", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin verifyOwner", err);
      ctx.badRequest(err.message || "Erreur lors de la vérification du propriétaire");
    }
  },

  async getLogements(ctx) {
    try {
      const result = await adminService.getLogements(ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur admin getLogements", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des logements");
    }
  },

  async getLogement(ctx) {
    try {
      const result = await adminService.getLogement(ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur admin getLogement", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du logement");
    }
  },

  async updateLogement(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await adminService.updateLogement(ctx.params.id, data);
      ctx.body = { message: "Logement mis à jour", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin updateLogement", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour du logement");
    }
  },

  async deleteLogement(ctx) {
    try {
      const result = await adminService.deleteLogement(ctx.params.id);
      ctx.body = { message: "Logement supprimé", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin deleteLogement", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression du logement");
    }
  },

  async validateLogement(ctx) {
    try {
      const result = await adminService.validateLogement(ctx.params.id, true);
      ctx.body = { message: "Logement validé", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin validateLogement", err);
      ctx.badRequest(err.message || "Erreur lors de la validation du logement");
    }
  },

  async rejectLogement(ctx) {
    try {
      const data = parseRequestData(ctx);
      const reason = data?.reason || "Annonce refusée par l'administration";
      const result = await adminService.validateLogement(ctx.params.id, false, reason);
      ctx.body = { message: "Logement rejeté", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin rejectLogement", err);
      ctx.badRequest(err.message || "Erreur lors du rejet du logement");
    }
  },

  async getColocationRequests(ctx) {
    try {
      const result = await adminService.getColocationRequests(ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur admin getColocationRequests", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des demandes de colocation");
    }
  },

  async deleteColocationRequest(ctx) {
    try {
      const result = await adminService.deleteColocationRequest(ctx.params.id);
      ctx.body = { message: "Demande de colocation supprimée", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin deleteColocationRequest", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression de la demande de colocation");
    }
  },

  async getConversations(ctx) {
    try {
      const result = await adminService.getConversations(ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur admin getConversations", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des conversations");
    }
  },

  async deleteMessage(ctx) {
    try {
      const result = await adminService.deleteMessage(ctx.params.id);
      ctx.body = { message: "Message supprimé", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin deleteMessage", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression du message");
    }
  },

  async getReviews(ctx) {
    try {
      const result = await adminService.getReviews(ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur admin getReviews", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des avis");
    }
  },

  async deleteReview(ctx) {
    try {
      const result = await adminService.deleteReview(ctx.params.id);
      ctx.body = { message: "Avis supprimé", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin deleteReview", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression de l'avis");
    }
  },

  async getReports(ctx) {
    try {
      const result = await adminService.getReports(ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur admin getReports", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des signalements");
    }
  },

  async resolveReport(ctx) {
    try {
      const result = await adminService.resolveReport(ctx.params.id);
      ctx.body = { message: "Signalement résolu", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin resolveReport", err);
      ctx.badRequest(err.message || "Erreur lors de la résolution du signalement");
    }
  },

  async closeReport(ctx) {
    try {
      const result = await adminService.closeReport(ctx.params.id);
      ctx.body = { message: "Signalement clos", data: result };
    } catch (err) {
      strapi.log.error("Erreur admin closeReport", err);
      ctx.badRequest(err.message || "Erreur lors de la clôture du signalement");
    }
  },

  async getAgentIAInteractions(ctx) {
    try {
      const result = await adminService.getAgentIAInteractions(ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur admin getAgentIAInteractions", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des interactions IA");
    }
  },

  async getSettings(ctx) {
    try {
      const result = await adminService.getSettings();
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur admin getSettings", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des paramètres");
    }
  },
};
