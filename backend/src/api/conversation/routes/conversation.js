"use strict";

module.exports = {
  routes: [
    {
      method: "POST",
      path: "/conversations",
      handler: "conversation.create",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/conversations",
      handler: "conversation.list",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/conversations/:id",
      handler: "conversation.findOne",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/conversations/:id/participants",
      handler: "conversation.getParticipants",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/conversations/:id/participants",
      handler: "conversation.addParticipant",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/conversations/:id/participants/:userId",
      handler: "conversation.removeParticipant",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/conversations/:id/accept",
      handler: "conversation.acceptRequest",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/conversations/:id/reject",
      handler: "conversation.rejectRequest",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/conversations/:id/archive",
      handler: "conversation.archive",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/conversations/:id/unarchive",
      handler: "conversation.unarchive",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/conversations/:id",
      handler: "conversation.delete",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/conversations/:id/messages",
      handler: "conversation.getMessages",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "POST",
      path: "/conversations/:id/messages",
      handler: "conversation.sendMessage",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/conversations/:id/messages/read-all",
      handler: "conversation.markAllMessagesRead",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/conversations/:id/messages/unread-count",
      handler: "conversation.unreadCount",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/conversations/:id/block",
      handler: "conversation.block",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/conversations/:id/unblock",
      handler: "conversation.unblock",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "DELETE",
      path: "/conversations/:id/messages/:messageId",
      handler: "conversation.deleteMessage",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "PUT",
      path: "/presence/heartbeat",
      handler: "conversation.presenceHeartbeat",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
  ],
};
