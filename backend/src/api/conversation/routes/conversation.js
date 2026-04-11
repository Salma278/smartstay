"use strict";

module.exports = {
  routes: [
    {
      method: "POST",
      path: "/conversations",
      handler: "conversation.createOrGet",
      config: {
        auth: false,
        policies: ["global::authMiddleware"],
      },
    },
    {
      method: "GET",
      path: "/conversations/my-conversations",
      handler: "conversation.getMyConversations",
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
  ],
};