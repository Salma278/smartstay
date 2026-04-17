"use strict";

module.exports = {
  routes: [
    {
      method: "POST",
      path: "/reports",
      handler: "report.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/reports/my-reports",
      handler: "report.myReports",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/reports/:id",
      handler: "report.findOne",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/reports/:id",
      handler: "report.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/reports",
      handler: "report.find",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/reports/:id/admin",
      handler: "report.findOneAdmin",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/reports/:id/status",
      handler: "report.updateStatus",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/reports/:id/resolve",
      handler: "report.resolve",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "DELETE",
      path: "/reports/:id/admin",
      handler: "report.adminDelete",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
  ],
};
