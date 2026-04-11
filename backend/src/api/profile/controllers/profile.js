"use strict";

module.exports = {
  async updateMe(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const {
        username,
        email,
        fullName,
        phone,
        university,
        bio,
      } = ctx.request.body || {};

      const updatedUser = await strapi.db
        .query("plugin::users-permissions.user")
        .update({
          where: { id: user.id },
          data: {
            username,
            email,
            fullName,
            phone,
            university,
            bio,
          },
        });

      ctx.send({
        message: "Profil mis à jour avec succès",
        user: updatedUser,
      });
    } catch (err) {
      ctx.badRequest(err.message || "Erreur mise à jour profil");
    }
  },
};