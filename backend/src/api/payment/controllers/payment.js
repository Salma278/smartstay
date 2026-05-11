"use strict";

const paymentService = require("../services/payment");

const parseRequestData = (ctx) => {
  const body = ctx.request.body || {};
  return body?.data !== undefined ? body.data : body;
};

const getRawBody = (ctx) => {
  const unparsedBody = ctx.request.body?.[Symbol.for("unparsedBody")];
  if (typeof ctx.request.rawBody === "string") return ctx.request.rawBody;
  if (Buffer.isBuffer(ctx.request.rawBody)) {
    return ctx.request.rawBody.toString("utf8");
  }
  if (typeof unparsedBody === "string") return unparsedBody;
  if (Buffer.isBuffer(unparsedBody)) return unparsedBody.toString("utf8");
  return "";
};

module.exports = {
  async createListingCheckoutSession(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await paymentService.createListingCheckoutSession(
        user.id,
        ctx.params.paymentId
      );

      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur payment.createListingCheckoutSession", err);
      ctx.badRequest(err.message || "Erreur lors de la création du paiement");
    }
  },

  async syncListingPayment(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await paymentService.syncListingPayment(
        user.id,
        ctx.params.paymentId,
        parseRequestData(ctx)
      );

      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur payment.syncListingPayment", err);
      ctx.badRequest(err.message || "Erreur lors de la synchronisation du paiement");
    }
  },

  async rejectMyPayment(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await paymentService.rejectMyPayment(
        user.id,
        ctx.params.paymentId,
        parseRequestData(ctx)?.reason
      );

      ctx.body = { message: "Paiement refusé", data: result };
    } catch (err) {
      strapi.log.error("Erreur payment.rejectMyPayment", err);
      ctx.badRequest(err.message || "Erreur lors du refus du paiement");
    }
  },

  async listMyPayments(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await paymentService.listMyPayments(user.id, ctx.query);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur payment.listMyPayments", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des paiements");
    }
  },

  async listAdminPayments(ctx) {
    try {
      const result = await paymentService.listAdminPayments(ctx.query, {
        actorUser: ctx.state?.user,
      });
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur payment.listAdminPayments", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des paiements admin");
    }
  },

  async rejectPayment(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await paymentService.rejectPayment(
        ctx.params.paymentId,
        data?.reason,
        { actorUser: ctx.state?.user }
      );
      ctx.body = { message: "Paiement refusé", data: result };
    } catch (err) {
      strapi.log.error("Erreur payment.rejectPayment", err);
      ctx.badRequest(err.message || "Erreur lors du refus du paiement");
    }
  },

  async createCheckoutSession(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await paymentService.createCheckoutSession(
        user.id,
        ctx.params.reservationId
      );

      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur payment.createCheckoutSession", err);
      ctx.badRequest(err.message || "Erreur lors de la création du paiement");
    }
  },

  async syncCheckoutSession(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await paymentService.syncCheckoutSession(
        user.id,
        ctx.params.reservationId,
        parseRequestData(ctx)
      );

      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur payment.syncCheckoutSession", err);
      ctx.badRequest(err.message || "Erreur lors de la synchronisation du paiement");
    }
  },

  async getPaymentStatus(ctx) {
    try {
      const user = ctx.state.user;
      if (!user || !user.id) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const result = await paymentService.getPaymentStatus(
        user.id,
        ctx.params.reservationId
      );

      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur payment.getPaymentStatus", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du paiement");
    }
  },

  async stripeWebhook(ctx) {
    try {
      const result = await paymentService.handleStripeWebhook(
        ctx.request.headers,
        getRawBody(ctx),
        ctx.request.body
      );
      ctx.body = result;
    } catch (err) {
      strapi.log.error("Erreur payment.stripeWebhook", err);
      ctx.status = 400;
      ctx.body = { error: err.message || "Webhook Stripe invalide" };
    }
  },

  async checkoutSuccess(ctx) {
    let syncResult = null;
    let syncError = null;
    const sessionId = ctx.query?.session_id;
    if (sessionId) {
      try {
        syncResult = await paymentService.syncCheckoutSessionFromRedirect(
          sessionId
        );
      } catch (err) {
        syncError = err;
        strapi.log.error("Erreur payment.checkoutSuccess sync", err);
      }
    }

    ctx.type = "html";
    ctx.body = paymentService.renderCheckoutResult(
      "success",
      sessionId,
      { syncResult, syncError }
    );
  },

  async checkoutCancel(ctx) {
    ctx.type = "html";
    ctx.body = paymentService.renderCheckoutResult(
      "cancel",
      ctx.query?.session_id
    );
  },
};
