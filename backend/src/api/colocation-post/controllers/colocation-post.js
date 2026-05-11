"use strict";

const service = require("../services/colocation-post");
const adminService = () => strapi.service("api::admin.admin");

const parseRequestData = (ctx) => {
  try {
    const body = ctx.request.body || {};
    if (body?.data !== undefined) {
      if (typeof body.data === "string") return JSON.parse(body.data);
      if (typeof body.data === "object" && body.data !== null) return body.data;
    }
    return body;
  } catch (error) {
    throw new Error("Champ data invalide, JSON attendu");
  }
};

module.exports = {
  async create(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.createPost(user.id, parseRequestData(ctx));
      ctx.body = { message: "Publication créée", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.create", err);
      ctx.badRequest(err.message || "Erreur création publication");
    }
  },

  async find(ctx) {
    try {
      const result = await service.listPosts();
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.find", err);
      ctx.badRequest(err.message || "Erreur récupération publications");
    }
  },

  async findOne(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.getPost(user.id, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.findOne", err);
      ctx.badRequest(err.message || "Erreur récupération publication");
    }
  },

  async update(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.updatePost(
        user.id,
        ctx.params.id,
        parseRequestData(ctx)
      );
      ctx.body = { message: "Publication mise à jour", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.update", err);
      ctx.badRequest(err.message || "Erreur mise à jour publication");
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.deletePost(user.id, ctx.params.id);
      ctx.body = { message: "Demande de suppression envoyée", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.delete", err);
      ctx.badRequest(err.message || "Erreur suppression publication");
    }
  },

  async adminUpdate(ctx) {
    try {
      const adminUser = ctx.state.user;
      if (!adminUser?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.adminUpdatePost(
        adminUser,
        ctx.params.id,
        parseRequestData(ctx)
      );
      await adminService().logAdminAction({
        adminUserId: adminUser.id,
        action: "COLOCATION_PUBLICATION_UPDATE",
        targetType: "colocation_publication",
        targetId: ctx.params.id,
        status: "success",
        details: { city: result?.city || null },
      });
      ctx.body = { message: "Publication colocation modifiée", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.adminUpdate", err);
      ctx.badRequest(err.message || "Erreur modification publication");
    }
  },

  async adminDelete(ctx) {
    try {
      const adminUser = ctx.state.user;
      if (!adminUser?.id) return ctx.unauthorized("Utilisateur non connecté");
      const data = parseRequestData(ctx);
      const queryReason =
        typeof ctx.query?.reason === "string" ? ctx.query.reason.trim() : "";
      const bodyReason = typeof data?.reason === "string" ? data.reason.trim() : "";
      const reason = bodyReason || queryReason;
      const result = await service.adminDeletePost(adminUser, ctx.params.id, {
        reason,
      });
      await adminService().logAdminAction({
        adminUserId: adminUser.id,
        action: "COLOCATION_PUBLICATION_DELETE",
        targetType: "colocation_publication",
        targetId: ctx.params.id,
        status: "success",
        details: { reason },
      });
      ctx.body = { message: "Publication colocation supprimée", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.adminDelete", err);
      ctx.badRequest(err.message || "Erreur suppression publication");
    }
  },

  async myPosts(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.listMyPosts(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.myPosts", err);
      ctx.badRequest(err.message || "Erreur récupération mes publications");
    }
  },

  async pending(ctx) {
    try {
      const adminUser = ctx.state.user;
      if (!adminUser?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.listPendingPosts(adminUser, ctx.query || {});
      ctx.body = { data: result.data, meta: result.meta };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.pending", err);
      ctx.badRequest(err.message || "Erreur récupération publications en attente");
    }
  },

  async approve(ctx) {
    try {
      const adminUser = ctx.state.user;
      if (!adminUser?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.validatePost(adminUser, ctx.params.id, {
        approved: true,
      });
      await adminService().logAdminAction({
        adminUserId: adminUser.id,
        action: "COLOCATION_PUBLICATION_APPROVE",
        targetType: "colocation_publication",
        targetId: ctx.params.id,
        status: "success",
        details: {
          moderationAction: result?.moderationAction || null,
          city: result?.city || null,
        },
      });
      ctx.body = { message: "Publication colocation validée", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.approve", err);
      ctx.badRequest(err.message || "Erreur validation publication");
    }
  },

  async reject(ctx) {
    try {
      const adminUser = ctx.state.user;
      if (!adminUser?.id) return ctx.unauthorized("Utilisateur non connecté");
      const data = parseRequestData(ctx);
      const reason = String(data?.reason || "").trim();
      if (!reason) {
        return ctx.badRequest("Le motif de refus est obligatoire");
      }
      const result = await service.validatePost(adminUser, ctx.params.id, {
        approved: false,
        reason,
      });
      await adminService().logAdminAction({
        adminUserId: adminUser.id,
        action: "COLOCATION_PUBLICATION_REJECT",
        targetType: "colocation_publication",
        targetId: ctx.params.id,
        status: "success",
        details: {
          reason,
          moderationAction: result?.moderationAction || null,
          city: result?.city || null,
        },
      });
      ctx.body = { message: "Publication colocation refusée", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.reject", err);
      ctx.badRequest(err.message || "Erreur refus publication");
    }
  },

  async contact(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.contactPost(user.id, ctx.params.id);
      ctx.body = { message: "Contact initié", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.contact", err);
      ctx.badRequest(err.message || "Erreur contact colocation");
    }
  },

  async contactByUser(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.contactUser(user.id, ctx.params.userId);
      ctx.body = { message: "Contact initié", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.contactByUser", err);
      ctx.badRequest(err.message || "Erreur contact colocataire");
    }
  },

  async chats(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.listMyChats(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.chats", err);
      ctx.badRequest(err.message || "Erreur récupération chats");
    }
  },

  async chatMessages(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.getChatMessages(user.id, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.chatMessages", err);
      ctx.badRequest(err.message || "Erreur récupération messages");
    }
  },

  async sendChatMessage(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.sendChatMessage(
        user.id,
        ctx.params.id,
        parseRequestData(ctx),
        ctx.request.files
      );
      ctx.body = { message: "Message envoyé", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.sendChatMessage", err);
      ctx.badRequest(err.message || "Erreur envoi message");
    }
  },

  async acceptChatRequest(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.acceptChatRequest(
        user.id,
        ctx.params.id,
        parseRequestData(ctx)
      );
      ctx.body = { message: "Demande acceptée", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.acceptChatRequest", err);
      ctx.badRequest(err.message || "Erreur acceptation demande");
    }
  },

  async rejectChatRequest(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.rejectChatRequest(
        user.id,
        ctx.params.id,
        parseRequestData(ctx)
      );
      ctx.body = { message: "Demande refusée", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.rejectChatRequest", err);
      ctx.badRequest(err.message || "Erreur refus demande");
    }
  },

  async markAllChatMessagesRead(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.markAllMessagesRead(user.id, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.markAllChatMessagesRead", err);
      ctx.badRequest(err.message || "Erreur lecture messages");
    }
  },

  async chatUnreadCount(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.unreadCount(user.id, ctx.params.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.chatUnreadCount", err);
      ctx.badRequest(err.message || "Erreur compteur messages");
    }
  },

  async blockChat(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.blockChat(user.id, ctx.params.id);
      ctx.body = { message: "Utilisateur bloqué", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.blockChat", err);
      ctx.badRequest(err.message || "Erreur blocage chat");
    }
  },

  async unblockChat(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.unblockChat(user.id, ctx.params.id);
      ctx.body = { message: "Utilisateur débloqué", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.unblockChat", err);
      ctx.badRequest(err.message || "Erreur déblocage chat");
    }
  },

  async deleteChatMessage(ctx) {
    try {
      const user = ctx.state.user;
      if (!user?.id) return ctx.unauthorized("Utilisateur non connecté");
      const result = await service.deleteChatMessage(
        user.id,
        ctx.params.id,
        ctx.params.messageId
      );
      ctx.body = { message: "Message supprimé", data: result };
    } catch (err) {
      strapi.log.error("Erreur colocation-post.deleteChatMessage", err);
      ctx.badRequest(err.message || "Erreur suppression message");
    }
  },
};
