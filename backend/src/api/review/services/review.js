"use strict";

const REVIEW_ENTITY = "api::review.review";
const RESERVATION_ENTITY = "api::reservation.reservation";
const STUDENT_ENTITY = "api::etudiant.etudiant";
const REVIEW_POPULATE = ["users_permissions_user", "etudiant", "logement", "logement.owner"];

const toNumber = (value) => {
  const number = Number(value);
  return Number.isFinite(number) ? number : null;
};

const normalizeString = (value) => {
  if (value === undefined || value === null) {
    return null;
  }

  const normalized = String(value).trim();
  return normalized.length ? normalized : null;
};

const calculateAverageRating = (reviews) => {
  if (!Array.isArray(reviews) || !reviews.length) {
    return null;
  }

  const total = reviews.reduce((sum, review) => sum + Number(review.rating || 0), 0);
  return Number((total / reviews.length).toFixed(2));
};

const getStudentProfileByUserId = async (userId) => {
  return await strapi.db.query(STUDENT_ENTITY).findOne({
    where: { user: Number(userId) },
  });
};

const getReservationById = async (reservationId) => {
  return await strapi.db.query(RESERVATION_ENTITY).findOne({
    where: { id: Number(reservationId) },
    populate: ["student", "logement", "logement.owner"],
  });
};

const getCompletedReservationForStudentAndLogement = async (studentId, logementId) => {
  return await strapi.db.query(RESERVATION_ENTITY).findOne({
    where: {
      student: Number(studentId),
      logement: Number(logementId),
      status: "completed",
    },
    populate: ["student", "logement", "logement.owner"],
  });
};

const getReviewById = async (reviewId) => {
  return await strapi.db.query(REVIEW_ENTITY).findOne({
    where: { id: Number(reviewId) },
    populate: REVIEW_POPULATE,
  });
};

module.exports = {
  async find() {
    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      populate: REVIEW_POPULATE,
    });

    return {
      totalReviews: reviews.length,
      averageRating: calculateAverageRating(reviews),
      reviews,
    };
  },

  async findOne(id) {
    const review = await getReviewById(id);
    if (!review) {
      throw new Error("Avis introuvable");
    }

    return review;
  },

  async getMyReviews(userId) {
    const student = await getStudentProfileByUserId(userId);
    if (!student) {
      throw new Error("Profil étudiant introuvable");
    }

    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      where: { etudiant: student.id },
      populate: REVIEW_POPULATE,
    });

    return {
      totalReviews: reviews.length,
      averageRating: calculateAverageRating(reviews),
      reviews,
    };
  },

  async getByLogement(logementId) {
    const logementNumber = toNumber(logementId);
    if (!logementNumber) {
      throw new Error("Identifiant de logement invalide");
    }

    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      where: { logement: logementNumber },
      populate: REVIEW_POPULATE,
    });

    return {
      logementId: logementNumber,
      totalReviews: reviews.length,
      averageRating: calculateAverageRating(reviews),
      reviews,
    };
  },

  async getByOwner(ownerId) {
    const ownerNumber = toNumber(ownerId);
    if (!ownerNumber) {
      throw new Error("Identifiant du propriétaire invalide");
    }

    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      where: { logement: { owner: ownerNumber } },
      populate: REVIEW_POPULATE,
    });

    return {
      ownerId: ownerNumber,
      totalReviews: reviews.length,
      averageRating: calculateAverageRating(reviews),
      reviews,
    };
  },

  async create(userId, data) {
    const reservationId = toNumber(data.reservation || data.reservationId || data.reservation_id);
    const logementId = toNumber(data.logement || data.logementId || data.logement_id);
    const rating = toNumber(data.rating);
    const comment = normalizeString(data.comment);

    if (!rating || rating < 1 || rating > 5) {
      throw new Error("La note doit être comprise entre 1 et 5");
    }

    const student = await getStudentProfileByUserId(userId);
    if (!student) {
      throw new Error("Profil étudiant introuvable");
    }

    let reservation = null;
    if (reservationId) {
      reservation = await getReservationById(reservationId);
    } else if (logementId) {
      reservation = await getCompletedReservationForStudentAndLogement(student.id, logementId);
    }

    if (!reservation) {
      throw new Error("Réservation terminée introuvable pour laisser un avis");
    }

    if (!reservation.student || reservation.student.id !== student.id) {
      throw new Error("Vous ne pouvez laisser un avis que sur votre propre réservation");
    }

    if (reservation.status !== "completed") {
      throw new Error("Vous ne pouvez laisser un avis que pour une réservation terminée");
    }

    const existingReview = await strapi.db.query(REVIEW_ENTITY).findOne({
      where: { reservation: reservation.id },
    });

    if (existingReview) {
      throw new Error("Un avis existe déjà pour cette réservation");
    }

    const review = await strapi.entityService.create(REVIEW_ENTITY, {
      data: {
        rating,
        comment,
        users_permissions_user: Number(userId),
        etudiant: student.id,
        logement: reservation.logement.id,
        reservation: reservation.id,
      },
      populate: REVIEW_POPULATE,
    });

    return review;
  },

  async update(userId, reviewId, data) {
    const review = await getReviewById(reviewId);
    if (!review) {
      throw new Error("Avis introuvable");
    }

    if (
      !review.users_permissions_user ||
      review.users_permissions_user.id !== Number(userId)
    ) {
      throw new Error("Vous ne pouvez modifier que votre propre avis");
    }

    const updatedData = {};
    if (data.comment !== undefined) {
      updatedData.comment = normalizeString(data.comment);
    }

    if (data.rating !== undefined) {
      const rating = toNumber(data.rating);
      if (!rating || rating < 1 || rating > 5) {
        throw new Error("La note doit être comprise entre 1 et 5");
      }
      updatedData.rating = rating;
    }

    if (!Object.keys(updatedData).length) {
      throw new Error("Aucune donnée modifiable fournie");
    }

    const updatedReview = await strapi.entityService.update(REVIEW_ENTITY, review.id, {
      data: updatedData,
      populate: REVIEW_POPULATE,
    });

    return updatedReview;
  },

  async delete(userId, reviewId) {
    const review = await getReviewById(reviewId);
    if (!review) {
      throw new Error("Avis introuvable");
    }

    if (
      !review.users_permissions_user ||
      review.users_permissions_user.id !== Number(userId)
    ) {
      throw new Error("Vous ne pouvez supprimer que votre propre avis");
    }

    await strapi.entityService.delete(REVIEW_ENTITY, review.id);

    return {
      deleted: true,
      reviewId: review.id,
    };
  },

  async adminDelete(reviewId) {
    const review = await getReviewById(reviewId);
    if (!review) {
      throw new Error("Avis introuvable");
    }

    await strapi.entityService.delete(REVIEW_ENTITY, review.id);

    return {
      deleted: true,
      reviewId: review.id,
    };
  },
};