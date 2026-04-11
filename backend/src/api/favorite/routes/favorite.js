"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/favorites/my-favorites",
      handler: "favorite.getMyFavorites",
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
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/favorites/:id",
      handler: "favorite.findOne",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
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
      path: "/favorites/:id",
      handler: "favorite.delete",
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
  ],
};