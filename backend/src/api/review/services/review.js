"use strict";

const REVIEW_ENTITY = "api::review.review";
const RESERVATION_ENTITY = "api::reservation.reservation";
const STUDENT_ENTITY = "api::etudiant.etudiant";
const CONVERSATION_ENTITY = "api::conversation.conversation";
const ROOMMATE_CHAT_ENTITY = "api::roommate-chat.roommate-chat";
const REVIEW_POPULATE = [
  "users_permissions_user",
  "reviewedUser",
  "etudiant",
  "logement",
  "logement.owner",
  "reservation",
  "conversation",
];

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

const getAcceptedConversationForUserAndLogement = async (userId, logementId) => {
  return await strapi.db.query(CONVERSATION_ENTITY).findOne({
    where: {
      logement: Number(logementId),
      student: Number(userId),
      contactStatus: "accepted",
    },
    populate: ["student", "owner", "logement", "contactRequestedBy"],
  });
};

const getReviewById = async (reviewId) => {
  return await strapi.db.query(REVIEW_ENTITY).findOne({
    where: { id: Number(reviewId) },
    populate: REVIEW_POPULATE,
  });
};

const getConversationById = async (conversationId) => {
  return await strapi.db.query(CONVERSATION_ENTITY).findOne({
    where: { id: Number(conversationId) },
    populate: ["student", "owner", "logement", "contactRequestedBy"],
  });
};

const getAcceptedConversationBetweenUsers = async (userId, reviewedUserId) => {
  return await strapi.db.query(CONVERSATION_ENTITY).findOne({
    where: {
      contactStatus: "accepted",
      $or: [
        { student: Number(userId), owner: Number(reviewedUserId) },
        { student: Number(reviewedUserId), owner: Number(userId) },
      ],
    },
    populate: ["student", "owner", "logement", "contactRequestedBy"],
  });
};

const getAcceptedRoommateChatBetweenUsers = async (userId, reviewedUserId) => {
  const participantKey = [Number(userId), Number(reviewedUserId)]
    .sort((a, b) => a - b)
    .join(":");

  return await strapi.db.query(ROOMMATE_CHAT_ENTITY).findOne({
    where: {
      contactStatus: "accepted",
      participantKey,
    },
    populate: ["users"],
  });
};

const isConversationParticipant = (conversation, userId) => {
  const studentId = conversation.student?.id || conversation.student;
  const ownerId = conversation.owner?.id || conversation.owner;
  return Number(studentId) === Number(userId) || Number(ownerId) === Number(userId);
};

const createStatsPayload = (reviews, extra = {}) => {
  return {
    ...extra,
    totalReviews: reviews.length,
    averageRating: calculateAverageRating(reviews),
    reviews,
  };
};

module.exports = {
  async find() {
    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      populate: REVIEW_POPULATE,
    });

    return createStatsPayload(reviews);
  },

  async findOne(id) {
    const review = await getReviewById(id);
    if (!review) {
      throw new Error("Avis introuvable");
    }

    return review;
  },

  async getMyReviews(userId) {
    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      where: { users_permissions_user: Number(userId) },
      populate: REVIEW_POPULATE,
    });

    return createStatsPayload(reviews, { userId: Number(userId) });
  },

  async getForUser(userId) {
    const targetUserId = toNumber(userId);
    if (!targetUserId) {
      throw new Error("Identifiant utilisateur invalide");
    }

    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      where: {
        reviewType: "user",
        reviewedUser: targetUserId,
      },
      populate: REVIEW_POPULATE,
    });

    return createStatsPayload(reviews, { reviewedUserId: targetUserId });
  },

  async getByLogement(logementId) {
    const logementNumber = toNumber(logementId);
    if (!logementNumber) {
      throw new Error("Identifiant de logement invalide");
    }

    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      where: { reviewType: "logement" },
      populate: REVIEW_POPULATE,
    });

    const filteredReviews = reviews.filter((review) => {
      const reviewLogementId = review.logement?.id || review.logement;
      return Number(reviewLogementId) === logementNumber;
    });

    return createStatsPayload(filteredReviews, { logementId: logementNumber });
  },

  async getByOwner(ownerId) {
    const ownerNumber = toNumber(ownerId);
    if (!ownerNumber) {
      throw new Error("Identifiant du propriétaire invalide");
    }

    const reviews = await strapi.db.query(REVIEW_ENTITY).findMany({
      where: { logement: { owner: ownerNumber }, reviewType: "logement" },
      populate: REVIEW_POPULATE,
    });

    return createStatsPayload(reviews, { ownerId: ownerNumber });
  },

  async create(userId, data) {
    const rating = toNumber(data.rating);
    const comment = normalizeString(data.comment);
    const reviewType =
      String(data.reviewType || (data.reviewedUserId ? "user" : "logement")).trim().toLowerCase();

    if (!rating || rating < 1 || rating > 5) {
      throw new Error("La note doit être comprise entre 1 et 5");
    }

    if (reviewType === "user") {
      const reviewedUserId = toNumber(data.reviewedUser || data.reviewedUserId);
      const conversationId = toNumber(data.conversation || data.conversationId);

      if (!reviewedUserId) {
        throw new Error("reviewedUserId est requis");
      }

      if (Number(reviewedUserId) === Number(userId)) {
        throw new Error("Vous ne pouvez pas vous noter vous-même");
      }

      let conversation = null;
      if (conversationId) {
        conversation = await getConversationById(conversationId);
        if (!conversation) {
          throw new Error("Conversation introuvable");
        }

        if (conversation.contactStatus !== "accepted") {
          throw new Error("La demande de contact doit être acceptée avant de laisser un avis");
        }

        if (!isConversationParticipant(conversation, userId)) {
          throw new Error("Vous ne pouvez noter qu'un utilisateur avec qui vous avez discuté");
        }

        if (!isConversationParticipant(conversation, reviewedUserId)) {
          throw new Error("Utilisateur ciblé invalide pour cette conversation");
        }
      } else {
        conversation = await getAcceptedConversationBetweenUsers(userId, reviewedUserId);
        const roommateChat = await getAcceptedRoommateChatBetweenUsers(userId, reviewedUserId);
        if (!conversation && !roommateChat) {
          throw new Error(
            "Une conversation acceptée est requise avant de laisser un avis utilisateur"
          );
        }
      }

      const existingReview = await strapi.db.query(REVIEW_ENTITY).findOne({
        where: {
          reviewType: "user",
          users_permissions_user: Number(userId),
          reviewedUser: Number(reviewedUserId),
          ...(conversation?.id ? { conversation: Number(conversation.id) } : {}),
        },
      });

      if (existingReview) {
        throw new Error("Vous avez déjà laissé un avis pour cet utilisateur dans cette conversation");
      }

      return await strapi.entityService.create(REVIEW_ENTITY, {
        data: {
          rating,
          comment,
          reviewType: "user",
          users_permissions_user: Number(userId),
          reviewedUser: Number(reviewedUserId),
          conversation: conversation?.id ? Number(conversation.id) : null,
          logement: conversation?.logement?.id || conversation?.logement || null,
        },
        populate: REVIEW_POPULATE,
      });
    }

    const reservationId = toNumber(data.reservation || data.reservationId || data.reservation_id);
    const logementId = toNumber(data.logement || data.logementId || data.logement_id);

    const student = await getStudentProfileByUserId(userId);
    if (!student) {
      throw new Error("Seul un étudiant peut noter et commenter un logement");
    }

    let reservation = null;
    let acceptedConversation = null;
    if (reservationId) {
      reservation = await getReservationById(reservationId);
    } else if (logementId) {
      reservation = await getCompletedReservationForStudentAndLogement(
        student.id,
        logementId
      );
      acceptedConversation = await getAcceptedConversationForUserAndLogement(userId, logementId);
    }

    if (!reservation && !acceptedConversation) {
      throw new Error(
        "Une réservation terminée ou une conversation acceptée est requise pour laisser un avis"
      );
    }

    if (reservation) {
      if (!reservation.student || reservation.student.id !== student.id) {
        throw new Error("Vous ne pouvez laisser un avis que sur votre propre réservation");
      }

      if (reservation.status !== "completed") {
        throw new Error("Vous ne pouvez laisser un avis que pour une réservation terminée");
      }
    }

    const targetLogementId =
      reservation?.logement?.id || reservation?.logement || logementId;

    const existingReview = await strapi.db.query(REVIEW_ENTITY).findOne({
      where: {
        reviewType: "logement",
        users_permissions_user: Number(userId),
        logement: Number(targetLogementId),
      },
    });

    if (existingReview) {
      throw new Error("Vous avez déjà laissé un avis pour ce logement");
    }

    return await strapi.entityService.create(REVIEW_ENTITY, {
      data: {
        rating,
        comment,
        reviewType: "logement",
        users_permissions_user: Number(userId),
        etudiant: student.id,
        logement: Number(targetLogementId),
        reservation: reservation?.id || null,
        conversation: acceptedConversation?.id || null,
      },
      populate: REVIEW_POPULATE,
    });
  },

  async update(userId, reviewId, data) {
    const review = await getReviewById(reviewId);
    if (!review) {
      throw new Error("Avis introuvable");
    }

    if (!review.users_permissions_user || review.users_permissions_user.id !== Number(userId)) {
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

    return await strapi.entityService.update(REVIEW_ENTITY, review.id, {
      data: updatedData,
      populate: REVIEW_POPULATE,
    });
  },

  async delete(userId, reviewId) {
    const review = await getReviewById(reviewId);
    if (!review) {
      throw new Error("Avis introuvable");
    }

    if (!review.users_permissions_user || review.users_permissions_user.id !== Number(userId)) {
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
