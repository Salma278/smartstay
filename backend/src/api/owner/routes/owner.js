"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/owners",
      handler: "owner.find",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/owners/:id",
      handler: "owner.findOne",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "POST",
      path: "/owners",
      handler: "owner.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/owners/:id",
      handler: "owner.update",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "DELETE",
      path: "/owners/:id",
      handler: "owner.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "POST",
      path: "/owner/login",
      handler: "owner.login",
      config: {
        auth: false,
      },
    },
    {
      method: "GET",
      path: "/owner/me",
      handler: "owner.getMyProfile",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "PUT",
      path: "/owner/me",
      handler: "owner.updateMyProfile",
      config: {
        auth: false,
        policies: [
          "global::authMiddleware",
          "global::userProtection",
          "global::isOwner",
        ],
      },
    },
    {
      method: "PUT",
      path: "/owner/me/photo",
      handler: "owner.updateMyPhoto",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
    {
      method: "DELETE",
      path: "/owner/me/photo",
      handler: "owner.deleteMyPhoto",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isOwner"],
      },
    },
  ],
};