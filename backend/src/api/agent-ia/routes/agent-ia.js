/*
 * TUN (Assistant IA - Routes):
 * - Hédha y3arref endpoints API mta3 assistant (path + method + handler).
 * - Kol route tconnecti request bel controller المناسب.
 * - El auth/policies yetsajlou hné bach n7afthou 3la access control.
 */
"use strict";

module.exports = {
  routes: [
    {
      method: "POST",
      path: "/agent-ia/messages",
      handler: "agent-ia.logMessages",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/agent-ia/chat",
      handler: "agent-ia.chat",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/ai-agent/chat",
      handler: "agent-ia.chat",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/agent-ia/recommendations",
      handler: "agent-ia.recommendations",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "GET",
      path: "/agent-ia/matching",
      handler: "agent-ia.matching",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "POST",
      path: "/agent-ia/generate-message",
      handler: "agent-ia.generateMessage",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/agent-ia/analyze-reviews",
      handler: "agent-ia.analyzeReviews",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/agent-ia/suggest-reservation",
      handler: "agent-ia.suggestReservation",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
      },
    },
    {
      method: "POST",
      path: "/agent-ia/explain-match",
      handler: "agent-ia.explainMatch",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/agent-ia/search",
      handler: "agent-ia.search",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
        description: "Intelligent search: parse → filter → score → explain",
      },
    },
    {
      method: "POST",
      path: "/agent-ia/refine-search",
      handler: "agent-ia.refineSearch",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isStudent"],
        description: "Refine search by relaxing criteria",
      },
    },
    {
      method: "GET",
      path: "/agent-ia/profile-directory",
      handler: "agent-ia.profileDirectory",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
        description: "Directory of public student/owner profiles for assistant lookup",
      },
    },
  ],
};
