"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/universities",
      handler: "university.find",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/universities/grouped",
      handler: "university.grouped",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/universities/:id",
      handler: "university.findOne",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "POST",
      path: "/universities",
      handler: "university.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
  ],
};
