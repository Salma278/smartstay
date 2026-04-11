"use strict";

module.exports = {
  async find() {
    const reviews = await strapi.db.query("api::review.review").findMany({
      populate: ["users_permissions_user", "logement"],
    });

    return reviews;
  },

  async findOne(id) {
    const review = await strapi.db.query("api::review.review").findOne({
      where: { id: Number(id) },
      populate: ["users_permissions_user", "logement"],
    });

    if (!review) throw new Error("Review introuvable");

    return review;
  },

  async create(userId, data) {
    const logementId = Number(data.logement);
    const rating = Number(data.rating);

    if (!logementId) throw new Error("Logement requis");

    if (!rating || rating < 1 || rating > 5) {
      throw new Error("Rating doit être entre 1 et 5");
    }

    const logement = await strapi.db.query("api::logement.logement").findOne({
      where: { id: logementId },
    });

    if (!logement) throw new Error("Logement introuvable");

    const existingReview = await strapi.db.query("api::review.review").findOne({
      where: {
        users_permissions_user: Number(userId),
        logement: logementId,
      },
    });

    if (existingReview) {
      throw new Error("Vous avez déjà fait un review pour ce logement");
    }

    const review = await strapi.entityService.create("api::review.review", {
      data: {
        comment: data.comment || null,
        rating: rating,
        users_permissions_user: Number(userId),
        logement: logementId,
      },
      populate: ["users_permissions_user", "logement"],
    });

    return review;
  },

  async update(userId, reviewId, data) {
    const review = await strapi.db.query("api::review.review").findOne({
      where: { id: Number(reviewId) },
      populate: ["users_permissions_user"],
    });

    if (!review) throw new Error("Review introuvable");

    if (
      !review.users_permissions_user ||
      review.users_permissions_user.id !== Number(userId)
    ) {
      throw new Error("Vous ne pouvez modifier que vos reviews");
    }

    const updatedData = {};

    if (data.comment !== undefined) {
      updatedData.comment = data.comment;
    }

    if (data.rating !== undefined) {
      const rating = Number(data.rating);

      if (!rating || rating < 1 || rating > 5) {
        throw new Error("Rating doit être entre 1 et 5");
      }

      updatedData.rating = rating;
    }

    const updatedReview = await strapi.entityService.update(
      "api::review.review",
      Number(reviewId),
      {
        data: updatedData,
        populate: ["users_permissions_user", "logement"],
      }
    );

    return updatedReview;
  },

  async delete(userId, reviewId) {
    const review = await strapi.db.query("api::review.review").findOne({
      where: { id: Number(reviewId) },
      populate: ["users_permissions_user"],
    });

    if (!review) throw new Error("Review introuvable");

    if (
      !review.users_permissions_user ||
      review.users_permissions_user.id !== Number(userId)
    ) {
      throw new Error("Vous ne pouvez supprimer que vos reviews");
    }

    const deletedReview = await strapi.entityService.delete(
      "api::review.review",
      Number(reviewId)
    );

    return deletedReview;
  },

  async getMyReviews(userId) {
    const reviews = await strapi.db.query("api::review.review").findMany({
      where: { users_permissions_user: Number(userId) },
      populate: ["users_permissions_user", "logement"],
    });

    return reviews;
  },
};