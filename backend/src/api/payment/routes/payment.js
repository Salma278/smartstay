"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/payments/my",
      handler: "payment.listMyPayments",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "POST",
      path: "/payments/:paymentId/checkout-session",
      handler: "payment.createListingCheckoutSession",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "POST",
      path: "/payments/:paymentId/sync",
      handler: "payment.syncListingPayment",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "PUT",
      path: "/payments/:paymentId/reject",
      handler: "payment.rejectMyPayment",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "GET",
      path: "/admin/payments",
      handler: "payment.listAdminPayments",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/payments/:paymentId/reject",
      handler: "payment.rejectPayment",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "POST",
      path: "/payments/reservations/:reservationId/checkout-session",
      handler: "payment.createCheckoutSession",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "POST",
      path: "/payments/reservations/:reservationId/sync",
      handler: "payment.syncCheckoutSession",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/payments/reservations/:reservationId/status",
      handler: "payment.getPaymentStatus",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/payments/webhooks/stripe",
      handler: "payment.stripeWebhook",
      config: {
        auth: false,
        policies: [],
      },
    },
    {
      method: "GET",
      path: "/payments/checkout/success",
      handler: "payment.checkoutSuccess",
      config: {
        auth: false,
        policies: [],
      },
    },
    {
      method: "GET",
      path: "/payments/checkout/cancel",
      handler: "payment.checkoutCancel",
      config: {
        auth: false,
        policies: [],
      },
    },
  ],
};
