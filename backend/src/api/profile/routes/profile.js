"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/profile/me",
      handler: "profile.me",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/profile",
      handler: "profile.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::userProtection"],
      },
    },
    {
      method: "PUT",
      path: "/profile/me",
      handler: "profile.updateMe",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::userProtection"],
      },
    },
    {
      method: "DELETE",
      path: "/profile/me",
      handler: "profile.deleteMe",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/profile/me/avatar",
      handler: "profile.updateAvatar",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/profile/me/avatar-base64",
      handler: "profile.updateAvatarBase64",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/profile/me/avatar",
      handler: "profile.updateAvatar",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/profile/me/avatar",
      handler: "profile.deleteAvatar",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/profile/me/preferences",
      handler: "profile.getPreferences",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/profile/me/preferences",
      handler: "profile.updatePreferences",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::userProtection"],
      },
    },
    {
      method: "GET",
      path: "/profile/user/:userId",
      handler: "profile.publicProfileByUser",
      config: {
        auth: false,
      },
    },
    {
      method: "GET",
      path: "/profile/:id",
      handler: "profile.publicProfile",
      config: {
        auth: false,
      },
    },
  ],
};
