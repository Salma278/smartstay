"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/colocation/match",
      handler: "colocation.matchColocation",
      config: {
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "POST",
      path: "/colocations",
      handler: "colocation.createRequest",
      config: {
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/colocations/my-requests",
      handler: "colocation.getMyRequests",
      config: {
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/colocations/received-requests",
      handler: "colocation.getReceivedRequests",
      config: {
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "PUT",
      path: "/colocations/:id/respond",
      handler: "colocation.respondToRequest",
      config: {
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "PUT",
      path: "/colocations/:id/cancel",
      handler: "colocation.cancelRequest",
      config: {
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/colocations/matches",
      handler: "colocation.findMatches",
      config: {
        policies: ["global::authMiddleware", "global::isStudent"],
      },    
    }
  ],
};
