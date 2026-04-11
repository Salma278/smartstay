"use strict";

const authService = require("../services/auth");

module.exports = {
  async register(ctx) {
    try {
      const data = ctx.request.body.data || ctx.request.body;
      const user = await authService.registerStudent(data);
      ctx.send(user);
    } catch (err) {
      ctx.badRequest(err.message);
    }
  },

  async login(ctx) {
    try {
      const data = await authService.loginUser(ctx.request.body);
      ctx.send(data);
    } catch (err) {
      ctx.badRequest(err.message);
    }
  },

  async forgotPassword(ctx) {
    try {
      const { email } = ctx.request.body;

      if (!email) {
        return ctx.badRequest("Email requis");
      }

      const data = await authService.forgotPassword(email);
      ctx.send(data);
    } catch (err) {
      ctx.badRequest(err.message);
    }
  },

  async resetPassword(ctx) {
    try {
      const { token, password } = ctx.request.body;

      if (!token || !password) {
        return ctx.badRequest("Token et password requis");
      }

      const data = await authService.resetPassword(token, password);
      ctx.send(data);
    } catch (err) {
      ctx.badRequest(err.message);
    }
  },

  async changePassword(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const { oldPassword, newPassword } = ctx.request.body;

      if (!oldPassword || !newPassword) {
        return ctx.badRequest("oldPassword et newPassword requis");
      }

      const data = await authService.changePassword(
        user.id,
        oldPassword,
        newPassword
      );

      ctx.send(data);
    } catch (err) {
      ctx.badRequest(err.message);
    }
  },

  async getMe(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = await authService.getMe(user.id);
      ctx.send(data);
    } catch (err) {
      ctx.badRequest(err.message);
    }
  },

  async updateProfile(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Utilisateur non connecté");
      }

      const data = await authService.updateProfile(user.id, ctx.request.body);
      ctx.send(data);
    } catch (err) {
      ctx.badRequest(err.message);
    }
  },
};