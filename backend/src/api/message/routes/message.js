"use strict";

module.exports = {
  routes: [
    {
      method: "GET",
      path: "/messages/:id",
      handler: "message.getById",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/messages/:id",
      handler: "message.update",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/messages/:id",
      handler: "message.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/messages/:id/read",
      handler: "message.markAsRead",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/messages/:id/attachments",
      handler: "message.addAttachment",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/messages/:id/attachments/:attachmentId",
      handler: "message.removeAttachment",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/messages/:id/reply",
      handler: "message.reply",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
  ],
};