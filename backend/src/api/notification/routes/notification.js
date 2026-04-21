"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/notifications",
      handler: "notification.list",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/notifications/my-notifications",
      handler: "notification.list",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/notifications/read-all",
      handler: "notification.markAllAsRead",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/notifications/unread-count",
      handler: "notification.unreadCount",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/notifications/clear-read",
      handler: "notification.clearRead",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/notifications/preferences",
      handler: "notification.updatePreferences",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/notifications/preferences",
      handler: "notification.getPreferences",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/notifications",
      handler: "notification.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware", "global::isAdmin"],
      },
    },
    {
      method: "POST",
      path: "/notifications/device-token",
      handler: "notification.registerDeviceToken",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/notifications/device-token",
      handler: "notification.unregisterDeviceToken",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/notifications/:id",
      handler: "notification.getById",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/notifications/:id/read",
      handler: "notification.markAsRead",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/notifications/:id",
      handler: "notification.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
  ],
};
