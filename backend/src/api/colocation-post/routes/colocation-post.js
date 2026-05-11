"use strict";

module.exports = {
  routes: [
    {
      method: "POST",
      path: "/colocation-posts",
      handler: "colocation-post.create",
      config: { auth: false, policies: ["global::authMiddleware"] },
    },
    {
      method: "GET",
      path: "/colocation-posts",
      handler: "colocation-post.find",
      config: { auth: false },
    },
    {
      method: "GET",
      path: "/colocation-posts/me",
      handler: "colocation-post.myPosts",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "GET",
      path: "/colocation-posts/pending",
      handler: "colocation-post.pending",
      config: { auth: false, policies: ["global::authMiddleware", "global::isAdmin"] },
    },
    {
      method: "PUT",
      path: "/colocation-posts/:id/approve",
      handler: "colocation-post.approve",
      config: { auth: false, policies: ["global::authMiddleware", "global::isAdmin"] },
    },
    {
      method: "PUT",
      path: "/colocation-posts/:id/reject",
      handler: "colocation-post.reject",
      config: { auth: false, policies: ["global::authMiddleware", "global::isAdmin"] },
    },
    {
      method: "GET",
      path: "/colocation-posts/:id",
      handler: "colocation-post.findOne",
      config: { auth: false, policies: ["global::authMiddleware"] },
    },
    {
      method: "PUT",
      path: "/colocation-posts/:id",
      handler: "colocation-post.update",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "DELETE",
      path: "/colocation-posts/:id",
      handler: "colocation-post.delete",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "PUT",
      path: "/colocation-posts/:id/admin-update",
      handler: "colocation-post.adminUpdate",
      config: { auth: false, policies: ["global::authMiddleware", "global::isAdmin"] },
    },
    {
      method: "DELETE",
      path: "/colocation-posts/:id/admin-delete",
      handler: "colocation-post.adminDelete",
      config: { auth: false, policies: ["global::authMiddleware", "global::isAdmin"] },
    },
    {
      method: "POST",
      path: "/colocation-posts/:id/contact",
      handler: "colocation-post.contact",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "POST",
      path: "/roommate-chats/contact-user/:userId",
      handler: "colocation-post.contactByUser",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "GET",
      path: "/roommate-chats",
      handler: "colocation-post.chats",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "GET",
      path: "/roommate-chats/:id/messages",
      handler: "colocation-post.chatMessages",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "POST",
      path: "/roommate-chats/:id/messages",
      handler: "colocation-post.sendChatMessage",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "PUT",
      path: "/roommate-chats/:id/accept",
      handler: "colocation-post.acceptChatRequest",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "PUT",
      path: "/roommate-chats/:id/reject",
      handler: "colocation-post.rejectChatRequest",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "PUT",
      path: "/roommate-chats/:id/messages/read-all",
      handler: "colocation-post.markAllChatMessagesRead",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "GET",
      path: "/roommate-chats/:id/messages/unread-count",
      handler: "colocation-post.chatUnreadCount",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "PUT",
      path: "/roommate-chats/:id/block",
      handler: "colocation-post.blockChat",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "PUT",
      path: "/roommate-chats/:id/unblock",
      handler: "colocation-post.unblockChat",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
    {
      method: "DELETE",
      path: "/roommate-chats/:id/messages/:messageId",
      handler: "colocation-post.deleteChatMessage",
      config: { auth: false, policies: ["global::authMiddleware", "global::isStudent"] },
    },
  ],
};
