"use strict";

const reviewService = require("../services/review");

module.exports = {
  async find(ctx) {
    try {
      const result = await reviewService.find();
      ctx.send(result);
    } catch (err) {
      console.error("Erreur find review", err.message);
      ctx.badRequest(err.message);
    }
  },

  async findOne(ctx) {
    try {
      const { id } = ctx.params;
      const result = await reviewService.findOne(id);
      ctx.send(result);
    } catch (err) {
      console.error("Erreur findOne review", err.message);
      ctx.badRequest(err.message);
    }
  },

  async create(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const data = ctx.request.body.data || ctx.request.body;
      const result = await reviewService.create(user.id, data);

      ctx.send({
        message: "Review créée avec succès",
        result,
      });
    } catch (err) {
      console.error("Erreur create review", err.message);
      ctx.badRequest(err.message);
    }
  },

  async update(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const data = ctx.request.body.data || ctx.request.body;

      const result = await reviewService.update(user.id, id, data);

      ctx.send({
        message: "Review mise à jour",
        result,
      });
    } catch (err) {
      console.error("Erreur update review", err.message);
      ctx.badRequest(err.message);
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const result = await reviewService.delete(user.id, id);

      ctx.send({
        message: "Review supprimée",
        result,
      });
    } catch (err) {
      console.error("Erreur delete review", err.message);
      ctx.badRequest(err.message);
    }
  },

  async getMyReviews(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await reviewService.getMyReviews(user.id);
      ctx.send(result);
    } catch (err) {
      console.error("Erreur getMyReviews", err.message);
      ctx.badRequest(err.message);
    }
  },
};