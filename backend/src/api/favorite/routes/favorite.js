"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/favorites/count",
      handler: "favorite.count",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/favorites/check/:logementId",
      handler: "favorite.check",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "DELETE",
      path: "/favorites/clear",
      handler: "favorite.clear",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/favorites",
      handler: "favorite.find",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "POST",
      path: "/favorites",
      handler: "favorite.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "DELETE",
      path: "/favorites/logement/:logementId",
      handler: "favorite.deleteByLogement",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/favorites/:id",
      handler: "favorite.findOne",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "DELETE",
      path: "/favorites/:id",
      handler: "favorite.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
  ],
};