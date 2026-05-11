"use strict";

module.exports = {
  routes: [
    {
      method: "POST",
      path: "/auth/login",
      handler: "auth.login",
      config: {
        auth: false,
      },
    },
    {
      method: "POST",
      path: "/auth/logout",
      handler: "auth.logout",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/auth/forgot-password",
      handler: "auth.forgotPassword",
      config: {
        auth: false,
      },
    },
    {
      method: "POST",
      path: "/auth/reset-password",
      handler: "auth.resetPassword",
      config: {
        auth: false,
      },
    },
    {
      method: "POST",
      path: "/auth/verify-reset-code",
      handler: "auth.verifyResetCode",
      config: {
        auth: false,
      },
    },
    {
      method: "POST",
      path: "/auth/change-password",
      handler: "auth.changePassword",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/auth/me",
      handler: "auth.me",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/auth/profile",
      handler: "auth.updateProfile",
      config: {
        auth: false,
        policies: ["global::userProtection"],
      },
    },
  ],
};
