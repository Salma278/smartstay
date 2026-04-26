"use strict";

const ownerService = require("../services/owner");
const adminService = require("../../admin/services/admin");

const parseRequestData = (ctx) => {
  try {
    const body = ctx.request.body || {};

    if (body?.data !== undefined) {
      if (typeof body.data === "string") {
        return JSON.parse(body.data);
      }

      if (typeof body.data === "object" && body.data !== null) {
        return body.data;
      }
    }

    return body;
  } catch (error) {
    throw new Error("Champ data invalide, JSON attendu");
  }
};

const isAdminActor = (user) => {
  const role = String(user?.user_role || "").trim().toLowerCase();
  const adminRole = String(user?.admin_role || "").trim().toLowerCase();
  return (
    role === "admin" ||
    role === "super_admin" ||
    adminRole === "admin" ||
    adminRole === "super_admin"
  );
};

const getRequestMeta = (ctx) => {
  const forwardedFor = ctx.request?.headers?.["x-forwarded-for"];
  const ipAddress =
    (Array.isArray(forwardedFor) ? forwardedFor[0] : forwardedFor)?.split(",")[0]?.trim() ||
    ctx.request?.ip ||
    null;
  return {
    adminUserId: ctx.state?.user?.id ? Number(ctx.state.user.id) : null,
    ipAddress,
    userAgent: ctx.request?.headers?.["user-agent"] || null,
  };
};

const writeAdminLog = async (ctx, payload) => {
  try {
    if (!isAdminActor(ctx.state?.user)) return;
    const meta = getRequestMeta(ctx);
    if (!meta.adminUserId) return;
    await adminService.logAdminAction({
      ...payload,
      ...meta,
    });
  } catch (error) {
    strapi.log.warn("Owner admin-log non enregistre", {
      message: error?.message,
      action: payload?.action,
      targetType: payload?.targetType,
      targetId: payload?.targetId,
    });
  }
};

module.exports = {
  async find(ctx) {
    try {
      const result = await ownerService.find({ actorUser: ctx.state?.user });
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur find owner", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération des owners");
    }
  },

  async findOne(ctx) {
    try {
      const { id } = ctx.params;
      const result = await ownerService.findOne(id, { actorUser: ctx.state?.user });
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur findOne owner", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du owner");
    }
  },

  async create(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await ownerService.create(data, { actorUser: ctx.state?.user });
      await writeAdminLog(ctx, {
        action: "OWNER_CREATE",
        targetType: "owner",
        targetId: result?.id,
        details: {
          ownerEmail: result?.user?.email || data?.email || null,
          ownerName: result?.agencyName || null,
          ownerZone: result?.owner_zone || data?.owner_zone || null,
        },
      });

      ctx.body = {
        message: "Owner créé avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur create owner", err);
      ctx.badRequest(err.message || "Erreur lors de la création du owner");
    }
  },

  async update(ctx) {
    try {
      const { id } = ctx.params;
      const data = parseRequestData(ctx);
      const result = await ownerService.update(id, data, { actorUser: ctx.state?.user });
      await writeAdminLog(ctx, {
        action: "OWNER_UPDATE",
        targetType: "owner",
        targetId: id,
        details: {
          updatedFields: Object.keys(data || {}),
          ownerEmail: result?.user?.email || null,
          ownerName: result?.agencyName || null,
        },
      });

      ctx.body = {
        message: "Owner mis à jour",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur update owner", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour du owner");
    }
  },

  async delete(ctx) {
    try {
      const { id } = ctx.params;
      const result = await ownerService.delete(id, { actorUser: ctx.state?.user });
      await writeAdminLog(ctx, {
        action: "OWNER_DELETE",
        targetType: "owner",
        targetId: id,
      });

      ctx.body = {
        message: "Owner supprimé",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur delete owner", err);
      ctx.badRequest(err.message || "Erreur lors de la suppression du owner");
    }
  },

  async login(ctx) {
    try {
      const data = parseRequestData(ctx);
      const result = await ownerService.login(data);

      ctx.body = {
        message: "Connexion réussie",
        ...result,
      };
    } catch (err) {
      strapi.log.error("Erreur login owner", err);
      ctx.badRequest(err.message || "Erreur lors de la connexion owner");
    }
  },

  async getMyProfile(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await ownerService.getMyProfile(user.id);
      ctx.body = { data: result };
    } catch (err) {
      strapi.log.error("Erreur getMyProfile", err);
      ctx.badRequest(err.message || "Erreur lors de la récupération du profil");
    }
  },

  async updateMyProfile(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const data = parseRequestData(ctx);
      const result = await ownerService.updateMyProfile(user.id, data);

      ctx.body = {
        message: "Profil owner mis à jour",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur updateMyProfile", err);
      ctx.badRequest(err.message || "Erreur lors de la mise à jour du profil");
    }
  },

  async updateMyPhoto(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const files = ctx.request.files || null;
      const result = await ownerService.updateMyPhoto(user.id, files);

      ctx.body = {
        message: "Photo principale mise à jour avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur updateMyPhoto", err);
      ctx.badRequest(
        err.message || "Erreur lors de la mise à jour de la photo"
      );
    }
  },

  async deleteMyPhoto(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await ownerService.deleteMyPhoto(user.id);

      ctx.body = {
        message: "Photo principale supprimée avec succès",
        data: result,
      };
    } catch (err) {
      strapi.log.error("Erreur deleteMyPhoto", err);
      ctx.badRequest(
        err.message || "Erreur lors de la suppression de la photo"
      );
    }
  },
};
