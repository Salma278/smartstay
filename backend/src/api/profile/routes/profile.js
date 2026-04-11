"use strict";

module.exports = {
  routes: [
    {
      method: "PUT",
      path: "/profile/me",
      handler: "profile.updateMe",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
  ],
};