"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/reservations/my-reservations",
      handler: "reservation.getMyReservations",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/reservations/owner-reservations",
      handler: "reservation.getOwnerReservations",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "POST",
      path: "/reservations",
      handler: "reservation.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/reservations/:id",
      handler: "reservation.getReservation",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/reservations/:id",
      handler: "reservation.update",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "DELETE",
      path: "/reservations/:id",
      handler: "reservation.cancel",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "PUT",
      path: "/reservations/:id/accept",
      handler: "reservation.accept",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "PUT",
      path: "/reservations/:id/refuse",
      handler: "reservation.refuse",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "PUT",
      path: "/reservations/:id/respond",
      handler: "reservation.respond",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "PUT",
      path: "/reservations/:id/cancel",
      handler: "reservation.cancel",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "PUT",
      path: "/reservations/:id/owner-cancel",
      handler: "reservation.ownerCancel",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "PUT",
      path: "/reservations/:id/complete",
      handler: "reservation.complete",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
  ],
};
