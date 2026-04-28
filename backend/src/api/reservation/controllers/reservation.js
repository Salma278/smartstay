"use strict";

const reservationService = require("../services/reservation");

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
  async getAvailableVisitSlots(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.getAvailableVisitSlots({
        logementId: ctx.query?.logementId,
        visitDate: ctx.query?.visitDate,
        preference: ctx.query?.preference,
      });

      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur reservation.getAvailableVisitSlots", err);
      ctx.badRequest(
        err.message || "Erreur lors de la récupération des créneaux"
      );
    }
  },

  async getMyBookings(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const queryUserId = Number(ctx.query?.userId);
      if (queryUserId && queryUserId !== Number(user.id)) {
        return ctx.forbidden("Accès refusé");
      }

      const result = await reservationService.getMyBookings(user.id, ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur reservation.getMyBookings", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des bookings");
    }
  },

  async getMyReservations(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.getMyReservations(user.id, ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur reservation.getMyReservations", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des réservations");
    }
  },

  async getOwnerReservations(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.getOwnerReservations(user.id, ctx.query);
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur reservation.getOwnerReservations", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des réservations");
    }
  },

  async getReservation(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.getReservation(user.id, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur reservation.getReservation", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération de la réservation");
    }
  },

  async create(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await reservationService.create(user.id, data);

      ctx.body = {
        message: "Réservation créée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.create", err);
      ctx.badRequest(err.message || "Erreur lors de la création de la réservation");
    }
  },

  async createVisitRequest(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await reservationService.create(user.id, {
        logementId: data?.logementId,
        visitDate: data?.visitDate,
        visitTime: data?.visitTime,
        message: data?.message,
        type: "visit",
      });

      ctx.body = {
        message: "Demande de visite envoyée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.createVisitRequest", err);
      ctx.badRequest(err.message || "Erreur lors de l'envoi de la demande de visite");
    }
  },

  async update(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await reservationService.update(user.id, ctx.params.id, data);

      ctx.body = {
        message: "Réservation mise à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.update", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour de la réservation");
    }
  },

  async cancel(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.cancel(user.id, ctx.params.id);
      ctx.body = {
        message: "Réservation annulée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.cancel", err);
      ctx.badRequest(err.message || "Erreur lors de l'annulation de la réservation");
    }
  },

  async ownerCancel(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await reservationService.ownerCancel(user.id, ctx.params.id, data);

      ctx.body = {
        message: "Réservation annulée par le propriétaire avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.ownerCancel", err);
      ctx.badRequest(err.message || "Erreur lors de l'annulation propriétaire");
    }
  },

  async accept(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.accept(user.id, ctx.params.id, parseRequestData(ctx));

      ctx.body = {
        message: "Réservation acceptée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.accept", err);
      ctx.badRequest(err.message || "Erreur lors de l'acceptation de la réservation");
    }
  },

  async acceptVisitRequest(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.accept(user.id, ctx.params.id, parseRequestData(ctx));

      ctx.body = {
        message: "Demande de visite acceptée",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.acceptVisitRequest", err);
      ctx.badRequest(err.message || "Erreur lors de l'acceptation de la demande de visite");
    }
  },

  async refuse(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.refuse(user.id, ctx.params.id, parseRequestData(ctx));

      ctx.body = {
        message: "Réservation refusée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.refuse", err);
      ctx.badRequest(err.message || "Erreur lors du refus de la réservation");
    }
  },

  async rejectVisitRequest(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.refuse(user.id, ctx.params.id, parseRequestData(ctx));

      ctx.body = {
        message: "Demande de visite refusée",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.rejectVisitRequest", err);
      ctx.badRequest(err.message || "Erreur lors du refus de la demande de visite");
    }
  },

  async proposeVisitTime(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await reservationService.proposeVisitTime(
        user.id,
        ctx.params.id,
        data
      );

      ctx.body = {
        message: "Nouvel horaire proposé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.proposeVisitTime", err);
      ctx.badRequest(
        err.message || "Erreur lors de la proposition d'un nouvel horaire"
      );
    }
  },

  async respond(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await reservationService.respond(user.id, ctx.params.id, data);

      ctx.body = {
        message: "Réponse à la réservation enregistrée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.respond", err);
      ctx.badRequest(err.message || "Erreur lors de la réponse à la réservation");
    }
  },

  async complete(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await reservationService.complete(user.id, ctx.params.id);
      ctx.body = {
        message: "Réservation complétée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur reservation.complete", err);
      ctx.badRequest(err.message || "Erreur lors de la complétion de la réservation");
    }
  },
};
