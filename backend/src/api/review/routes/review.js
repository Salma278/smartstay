"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/reviews",
      handler: "review.find",
      config: {
        auth: false,
      },
    },
    {
      method: "GET",
      path: "/reviews/my-reviews",
      handler: "review.getMyReviews",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/reviews/user/:userId",
      handler: "review.getForUser",
      config: {
        auth: false,
      },
    },
    {
      method: "GET",
      path: "/reviews/logement/:logementId",
      handler: "review.getByLogement",
      config: {
        auth: false,
      },
    },
    {
      method: "GET",
      path: "/reviews/owner/:ownerId",
      handler: "review.getByOwner",
      config: {
        auth: false,
      },
    },
    {
      method: "GET",
      path: "/reviews/:id",
      handler: "review.findOne",
      config: {
        auth: false,
      },
    },
    {
      method: "POST",
      path: "/reviews",
      handler: "review.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/reviews/:id",
      handler: "review.update",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/reviews/:id",
      handler: "review.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/reviews/:id/admin",
      handler: "review.adminDelete",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
  ],
};
