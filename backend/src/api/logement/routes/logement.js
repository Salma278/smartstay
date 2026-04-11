"use strict";

module.exports = {
  routes: [
    // IMPORTANT:
    // les routes spécifiques doivent être AVANT /logements/:id

    {
      method: "GET",
      path: "/logements/my-logements",
      handler: "logement.getMyLogements",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "POST",
      path: "/logements",
      handler: "logement.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "PUT",
      path: "/logements/:id",
      handler: "logement.update",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "DELETE",
      path: "/logements/:id",
      handler: "logement.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "DELETE",
      path: "/logements/:id/images/:imageId",
      handler: "logement.deleteImage",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "PUT",
      path: "/logements/:id/images/:imageId",
      handler: "logement.replaceImage",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },

    // routes publiques générales
    {
      method: "GET",
      path: "/logements",
      handler: "logement.find",
      config: {
        auth: false,
      },
    },
    {
      method: "GET",
      path: "/logements/:id",
      handler: "logement.findOne",
      config: {
        auth: false,
      },
    },
  ],
};