"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/admin/me",
      handler: "admin.me",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/stats",
      handler: "admin.stats",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/dashboard",
      handler: "admin.dashboard",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/dashboard/stats",
      handler: "admin.dashboardStats",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/dashboard/evolution",
      handler: "admin.dashboardEvolution",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/dashboard/rejection-analysis",
      handler: "admin.dashboardRejectionAnalysis",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/users",
      handler: "admin.getUsers",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/audit-logs",
      handler: "admin.getAuditLogs",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/activity",
      handler: "admin.getActivity",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/users/:id",
      handler: "admin.getUser",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "POST",
      path: "/admin/users",
      handler: "admin.createUser",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/users/:id",
      handler: "admin.updateUser",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "DELETE",
      path: "/admin/users/:id",
      handler: "admin.deleteUser",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/users/:id/block",
      handler: "admin.blockUser",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/users/:id/verify-owner",
      handler: "admin.verifyOwner",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/logements",
      handler: "admin.getLogements",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "POST",
      path: "/admin/logements",
      handler: "admin.createLogement",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/logements/:id",
      handler: "admin.getLogement",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/logements/:id",
      handler: "admin.updateLogement",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "DELETE",
      path: "/admin/logements/:id",
      handler: "admin.deleteLogement",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/logement-delete-requests",
      handler: "admin.getLogementDeleteRequests",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/logement-delete-requests/:id/approve",
      handler: "admin.approveLogementDeleteRequest",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/logement-delete-requests/:id/reject",
      handler: "admin.rejectLogementDeleteRequest",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/logement-update-requests",
      handler: "admin.getLogementUpdateRequests",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/logement-update-requests/:id/approve",
      handler: "admin.approveLogementUpdateRequest",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/logement-update-requests/:id/reject",
      handler: "admin.rejectLogementUpdateRequest",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/logements/:id/validate",
      handler: "admin.validateLogement",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/logements/:id/reject",
      handler: "admin.rejectLogement",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/colocations/requests",
      handler: "admin.getColocationRequests",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "DELETE",
      path: "/admin/colocations/requests/:id",
      handler: "admin.deleteColocationRequest",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/conversations",
      handler: "admin.getConversations",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "DELETE",
      path: "/admin/messages/:id",
      handler: "admin.deleteMessage",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/reviews",
      handler: "admin.getReviews",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "DELETE",
      path: "/admin/reviews/:id",
      handler: "admin.deleteReview",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/reports",
      handler: "admin.getReports",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/reports/:id/resolve",
      handler: "admin.resolveReport",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "PUT",
      path: "/admin/reports/:id/close",
      handler: "admin.closeReport",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/agent-ia/interactions",
      handler: "admin.getAgentIAInteractions",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "GET",
      path: "/admin/settings",
      handler: "admin.getSettings",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
  ],
};
