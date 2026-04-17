"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/matching/students",
      handler: "matching.findStudentMatches",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/matching/logements",
      handler: "matching.findLogementMatches",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/matching",
      handler: "matching.listMatches",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/matching/:id/accept",
      handler: "matching.acceptMatch",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/matching/:id/reject",
      handler: "matching.rejectMatch",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/matching/:id/expire",
      handler: "matching.expireMatch",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
  ],
};