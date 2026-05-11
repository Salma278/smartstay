"use strict";

const notificationService = require("../../notification/services/notification");
const conversationService = require("../../conversation/services/conversation");
const firebaseAdmin = require("../../../firebase/admin");

const RESERVATION_POPULATE = {
  student: {
    populate: ["user", "photo"],
  },
  logement: {
    populate: {
      images: true,
      owner: {
        populate: ["user"],
      },
    },
  },
};

const VALID_TYPES = ["visit", "booking"];
const APPROVED_LOGEMENT_STATUSES = ["approved", "APPROVED"];
const REQUIRED_PUBLICATION_PAYMENT_STATUS = "paid";
const ACTIVE_BOOKING_STATUSES = ["pending", "accepted", "confirmed"];
const ACTIVE_VISIT_STATUSES = ["pending", "accepted"];
const GLOBAL_VISIT_START_MINUTES = 8 * 60;
const GLOBAL_VISIT_END_MINUTES = 20 * 60;
const DEFAULT_PAYMENT_CURRENCY = String(
  process.env.PAYMENT_CURRENCY || process.env.STRIPE_PAYMENT_CURRENCY || "tnd"
)
  .trim()
  .toLowerCase();
const DEFAULT_VISIT_AVAILABILITY = {
  startTime: "08:00",
  endTime: "20:00",
  slotDurationMinutes: 60,
  enabled: true,
};

const getReservationTypeLabel = (type) =>
  type === "visit" ? "visite" : "réservation";

const assertLogementCanReceiveReservation = (logement) => {
  if (!APPROVED_LOGEMENT_STATUSES.includes(logement?.moderationStatus)) {
    throw new Error("Ce logement n'est pas approuvé pour réservation");
  }

  if (logement?.publicationPaymentStatus !== REQUIRED_PUBLICATION_PAYMENT_STATUS) {
    throw new Error("Ce logement n'est pas encore activé pour réservation");
  }
};

const getCreateNotificationText = (type) => {
  const label = getReservationTypeLabel(type);
  return {
    title: `Nouvelle demande de ${label}`,
    message: `Une nouvelle demande de ${label} a été faite pour votre logement.`,
  };
};

const getOwnerResponseNotificationText = (type, status) => {
  const label = getReservationTypeLabel(type);
  const statusLabels = {
    accepted: "acceptée",
    rejected: "rejetée",
    proposed: "mise à jour",
    completed: "complétée",
    cancelled: "annulée",
  };
  const statusLabel = statusLabels[status] || status;

  return {
    title: `Demande de ${label} ${statusLabel}`,
    message: `Votre demande de ${label} a été ${statusLabel}.`,
  };
};

const getCancelNotificationText = (type) => {
  const label = getReservationTypeLabel(type);
  return {
    title: "Réservation annulée",
    message:
      type === "booking"
        ? "La réservation a été annulée par l'étudiant."
        : `La demande de ${label} a été annulée par l'étudiant.`,
  };
};

const getOwnerCancelNotificationText = (type) => {
  const label = getReservationTypeLabel(type);
  return {
    title: "Réservation annulée par le propriétaire",
    message:
      type === "booking"
        ? "Le propriétaire a annulé votre réservation."
        : `Le propriétaire a annulé votre demande de ${label}.`,
  };
};

const getEtudiantByUserId = async (userId) => {
  const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { user: Number(userId) },
    populate: ["user", "photo"],
  });

  if (!etudiant) {
    throw new Error("Profil étudiant introuvable");
  }

  if (etudiant.user && typeof etudiant.user !== "object") {
    etudiant.user = { id: Number(etudiant.user) };
  }

  return etudiant;
};

const getOwnerByUserId = async (userId) => {
  const owner = await strapi.db.query("api::owner.owner").findOne({
    where: { user: Number(userId) },
    populate: ["user"],
  });

  if (!owner) {
    throw new Error("Profil propriétaire introuvable");
  }

  if (owner.user && typeof owner.user !== "object") {
    owner.user = { id: Number(owner.user) };
  }

  return owner;
};

const getLogementById = async (logementId) => {
  if (!logementId) {
    throw new Error("logementId est requis");
  }

  const logement = await strapi.db.query("api::logement.logement").findOne({
    where: { id: Number(logementId) },
    populate: {
      owner: {
        populate: ["user"],
      },
      images: true,
    },
  });

  if (!logement) {
    throw new Error("Logement introuvable");
  }

  return logement;
};

const normalizeDate = (value, type = "date") => {
  if (!value) {
    return null;
  }

  const date = new Date(value);
  if (Number.isNaN(date.getTime())) {
    throw new Error(`${type} invalide`);
  }

  if (type === "date") {
    return date.toISOString().slice(0, 10);
  }

  return date.toISOString();
};

const getReservationById = async (reservationId) => {
  const reservation = await strapi.db.query("api::reservation.reservation").findOne({
    where: { id: Number(reservationId) },
    populate: RESERVATION_POPULATE,
  });

  if (!reservation) {
    throw new Error("Réservation introuvable");
  }

  return reservation;
};

const getUserDisplayName = (user) => {
  if (!user) {
    return null;
  }

  return (
    user.username ||
    user.email ||
    `${user.firstName || ""} ${user.lastName || ""}`.trim() ||
    String(user.id)
  );
};

const buildReservationFirestorePayload = (reservation, options = {}) => {
  const logement = reservation.logement || {};
  const student = reservation.student || {};
  const owner = logement.owner || {};
  const studentUser = student.user || {};
  const ownerUser = owner.user || {};

  const payload = {
    propertyId: String(logement.id),
    propertyTitle: logement.title || logement.name || "Logement",
    studentId: String(studentUser.id || student.id || ""),
    studentName: getUserDisplayName(studentUser) || "Étudiant",
    ownerId: String(ownerUser.id || ""),
    ownerName: getUserDisplayName(ownerUser) || "Propriétaire",
    status: reservation.status,
    paymentStatus: reservation.paymentStatus || null,
    paymentAmount: reservation.paymentAmount ? Number(reservation.paymentAmount) : null,
    paymentCurrency: reservation.paymentCurrency || null,
    price: logement.price ? Number(logement.price) : null,
  };

  if (options.includeCreatedAt) {
    payload.createdAt =
      firebaseAdmin.admin.firestore.FieldValue.serverTimestamp();
  }

  return payload;
};

const buildPagination = (query = {}) => {
  const page = Math.max(Number(query.page) || 1, 1);
  const pageSize = Math.min(Math.max(Number(query.pageSize) || 10, 1), 100);
  const start = (page - 1) * pageSize;
  return { page, pageSize, start };
};

const buildSort = (query = {}) => {
  const sortBy = ["createdAt", "requestedDate", "startDate", "endDate", "id"].includes(
    query.sortBy
  )
    ? query.sortBy
    : "createdAt";
  const sortOrder = query.sortOrder === "asc" ? "asc" : "desc";
  return { [sortBy]: sortOrder };
};

const buildReservationQuery = (baseWhere = {}, query = {}) => {
  const where = { ...baseWhere };

  if (query.logementId) {
    where.logement = Number(query.logementId);
  }

  if (query.status) {
    where.status = query.status;
  }

  if (query.type) {
    where.type = query.type;
  }

  if (query.dateFrom || query.dateTo) {
    where.createdAt = {};
    if (query.dateFrom) {
      where.createdAt.$gte = new Date(query.dateFrom).toISOString();
    }
    if (query.dateTo) {
      where.createdAt.$lte = new Date(query.dateTo).toISOString();
    }
  }

  return where;
};

const findBookingConflict = async (
  logementId,
  startDate,
  endDate,
  excludeReservationId = null
) => {
  const where = {
    logement: Number(logementId),
    status: { $in: ACTIVE_BOOKING_STATUSES },
    startDate: { $lte: endDate },
    endDate: { $gte: startDate },
  };

  if (excludeReservationId) {
    where.id = { $ne: Number(excludeReservationId) };
  }

  const count = await strapi.db.query("api::reservation.reservation").count({
    where,
  });

  return count > 0;
};

const parseMinutesFromSlot = (value) => {
  const text = String(value || "").trim();
  const match = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec(text);
  if (!match) {
    throw new Error("visitTime invalide, format attendu HH:mm");
  }
  const hours = Number(match[1]);
  const minutes = Number(match[2]);
  return { text: `${String(hours).padStart(2, "0")}:${match[2]}`, total: hours * 60 + minutes };
};

const toPositiveInteger = (value, fallback) => {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed <= 0) {
    return fallback;
  }
  return Math.round(parsed);
};

const resolveVisitAvailability = (logement) => {
  const raw = logement?.visitAvailability || {};
  const startText = raw.startTime || DEFAULT_VISIT_AVAILABILITY.startTime;
  const endText = raw.endTime || DEFAULT_VISIT_AVAILABILITY.endTime;
  const start = parseMinutesFromSlot(startText);
  const end = parseMinutesFromSlot(endText);

  const boundedStart = Math.max(start.total, GLOBAL_VISIT_START_MINUTES);
  const boundedEnd = Math.min(end.total, GLOBAL_VISIT_END_MINUTES);

  if (boundedEnd < boundedStart) {
    throw new Error("visitAvailability invalide: endTime doit être après startTime");
  }

  return {
    enabled: raw.enabled !== false,
    startTime: `${String(Math.floor(boundedStart / 60)).padStart(2, "0")}:${String(
      boundedStart % 60
    ).padStart(2, "0")}`,
    endTime: `${String(Math.floor(boundedEnd / 60)).padStart(2, "0")}:${String(
      boundedEnd % 60
    ).padStart(2, "0")}`,
    startMinutes: boundedStart,
    endMinutes: boundedEnd,
    slotDurationMinutes: toPositiveInteger(raw.slotDurationMinutes, DEFAULT_VISIT_AVAILABILITY.slotDurationMinutes),
  };
};

const buildAllowedVisitSlots = (availability) => {
  const slots = [];
  let cursor = availability.startMinutes;
  while (cursor <= availability.endMinutes) {
    const hours = String(Math.floor(cursor / 60)).padStart(2, "0");
    const minutes = String(cursor % 60).padStart(2, "0");
    slots.push(`${hours}:${minutes}`);
    cursor += availability.slotDurationMinutes;
  }
  return slots;
};

const isVisitTimeInsideAvailability = ({ totalMinutes, availability }) => {
  return (
    totalMinutes >= availability.startMinutes &&
    totalMinutes <= availability.endMinutes &&
    totalMinutes >= GLOBAL_VISIT_START_MINUTES &&
    totalMinutes <= GLOBAL_VISIT_END_MINUTES
  );
};

const assertVisitTimeAllowed = ({ parsedSlot, availability }) => {
  if (!isVisitTimeInsideAvailability({ totalMinutes: parsedSlot.total, availability })) {
    throw new Error("L'heure demandée est hors des créneaux autorisés");
  }
};

const getPreferenceWindow = (preference) => {
  const normalized = String(preference || "").trim().toLowerCase();
  if (normalized === "matin") return { start: 8 * 60, end: 11 * 60, anchor: 10 * 60 };
  if (normalized === "apres-midi" || normalized === "après-midi") {
    return { start: 12 * 60, end: 16 * 60, anchor: 14 * 60 };
  }
  if (normalized === "soir") return { start: 17 * 60, end: 20 * 60, anchor: 18 * 60 };
  return null;
};

const normalizeVisitRequestDate = (value) => {
  if (!value) {
    throw new Error("visitDate est requis");
  }
  const asDate = new Date(value);
  if (Number.isNaN(asDate.getTime())) {
    throw new Error("visitDate invalide");
  }
  return {
    dateOnly: asDate.toISOString().slice(0, 10),
    startOfDayIso: new Date(`${asDate.toISOString().slice(0, 10)}T00:00:00.000Z`).toISOString(),
    endOfDayIso: new Date(`${asDate.toISOString().slice(0, 10)}T23:59:59.999Z`).toISOString(),
  };
};

const buildVisitDateTimeIso = (dateOnly, slotText) => {
  return new Date(`${dateOnly}T${slotText}:00.000Z`).toISOString();
};

const findVisitConflict = async ({ logementId, visitDate, visitTime, excludeReservationId = null }) => {
  const day = normalizeVisitRequestDate(visitDate);
  const where = {
    logement: Number(logementId),
    type: "visit",
    status: { $in: ACTIVE_VISIT_STATUSES },
    visitTime,
    visitDate: {
      $gte: day.startOfDayIso,
      $lte: day.endOfDayIso,
    },
  };

  if (excludeReservationId) {
    where.id = { $ne: Number(excludeReservationId) };
  }

  const count = await strapi.db.query("api::reservation.reservation").count({ where });
  return count > 0;
};

const restoreConversation = async (conversation, studentUserId, ownerUserId) => {
  if (!conversation || !conversation.id) {
    return null;
  }

  await strapi.entityService.update("api::conversation.conversation", conversation.id, {
    data: {
      archivedBy: {
        disconnect: [{ id: studentUserId }, { id: ownerUserId }],
      },
      deletedBy: {
        disconnect: [{ id: studentUserId }, { id: ownerUserId }],
      },
    },
  });

  return await strapi.db.query("api::conversation.conversation").findOne({
    where: { id: conversation.id },
  });
};

const disableConversationForBoth = async (
  conversation,
  studentUserId,
  ownerUserId
) => {
  if (!conversation || !conversation.id) {
    return null;
  }

  await strapi.entityService.update("api::conversation.conversation", conversation.id, {
    data: {
      deletedBy: {
        connect: [{ id: studentUserId }, { id: ownerUserId }],
      },
    },
  });

  return await strapi.db.query("api::conversation.conversation").findOne({
    where: { id: conversation.id },
  });
};

const archiveConversationForBoth = async (
  conversation,
  studentUserId,
  ownerUserId
) => {
  if (!conversation || !conversation.id) {
    return null;
  }

  await strapi.entityService.update("api::conversation.conversation", conversation.id, {
    data: {
      archivedBy: {
        connect: [{ id: studentUserId }, { id: ownerUserId }],
      },
    },
  });

  return await strapi.db.query("api::conversation.conversation").findOne({
    where: { id: conversation.id },
  });
};

const createOrActivateChat = async (studentUserId, logementId) => {
  const conversation = await conversationService.createConversation(
    { id: studentUserId },
    { logementId: Number(logementId) }
  );

  const logement = await getLogementById(logementId);
  const ownerUserId = logement.owner?.user?.id;

  if (!ownerUserId) {
    return conversation;
  }

  await restoreConversation(conversation, studentUserId, ownerUserId);
  return conversation;
};

const listTakenVisitSlots = async ({ logementId, visitDate, excludeReservationId = null }) => {
  const day = normalizeVisitRequestDate(visitDate);
  const where = {
    logement: Number(logementId),
    type: "visit",
    status: { $in: ACTIVE_VISIT_STATUSES },
    visitDate: {
      $gte: day.startOfDayIso,
      $lte: day.endOfDayIso,
    },
  };

  if (excludeReservationId) {
    where.id = { $ne: Number(excludeReservationId) };
  }

  const reservations = await strapi.db.query("api::reservation.reservation").findMany({
    where,
    select: ["visitTime"],
    limit: 500,
  });

  return new Set(
    reservations
      .map((item) => String(item?.visitTime || "").trim())
      .filter(Boolean)
  );
};

module.exports = {
  async create(userId, data) {
    const student = await getEtudiantByUserId(userId);

    if (!data?.logementId) {
      throw new Error("logementId est requis");
    }

    const normalizedType =
      data?.type === "visit" || data?.type === "booking"
        ? data.type
        : data?.type == null && data?.visitDate
        ? "visit"
        : data?.type;

    if (!normalizedType || !VALID_TYPES.includes(normalizedType)) {
      throw new Error("type doit être visit ou booking");
    }

    const logement = await getLogementById(data.logementId);
    const ownerUserId = logement.owner?.user?.id;

    assertLogementCanReceiveReservation(logement);

    if (!ownerUserId) {
      throw new Error("Propriétaire du logement introuvable");
    }

    if (Number(ownerUserId) === Number(userId)) {
      throw new Error("Vous ne pouvez pas réserver votre propre logement");
    }

    let visitDate = null;
    let visitTime = null;
    let startDate = null;
    let endDate = null;
    let numberOfMonths = null;

    if (normalizedType === "visit") {
      const availability = resolveVisitAvailability(logement);
      if (!availability.enabled) {
        throw new Error("Les visites sont désactivées pour ce logement");
      }

      let requestedSlot = String(data?.visitTime || "").trim();
      const visitDay = normalizeVisitRequestDate(data?.visitDate);

      if (!requestedSlot && data?.visitDate) {
        const parsed = new Date(data.visitDate);
        if (!Number.isNaN(parsed.getTime())) {
          requestedSlot =
            `${String(parsed.getUTCHours()).padStart(2, "0")}:${String(parsed.getUTCMinutes()).padStart(2, "0")}`;
        }
      }

      if (!requestedSlot) {
        throw new Error("visitTime est requis");
      }

      const parsedSlot = parseMinutesFromSlot(requestedSlot);
      assertVisitTimeAllowed({ parsedSlot, availability });

      const hasVisitConflict = await findVisitConflict({
        logementId: logement.id,
        visitDate: visitDay.dateOnly,
        visitTime: parsedSlot.text,
      });
      if (hasVisitConflict) {
        throw new Error("Ce créneau est déjà pris. Choisis un autre horaire.");
      }

      visitTime = parsedSlot.text;
      visitDate = buildVisitDateTimeIso(visitDay.dateOnly, visitTime);
    }

    if (normalizedType === "booking") {
      startDate = data.startDate ? normalizeDate(data.startDate, "date") : null;
      endDate = data.endDate ? normalizeDate(data.endDate, "date") : null;
      numberOfMonths = data.numberOfMonths ? Number(data.numberOfMonths) : null;

      if ((data.startDate || data.endDate) && (!startDate || !endDate)) {
        throw new Error("startDate et endDate sont requis pour une réservation");
      }

      if (startDate && endDate) {
        if (startDate > endDate) {
          throw new Error("La date de début doit précéder la date de fin");
        }

        const hasConflict = await findBookingConflict(
          logement.id,
          startDate,
          endDate
        );
        if (hasConflict) {
          throw new Error("Ce logement est déjà réservé sur cette période");
        }
      }
    }

    const reservation = await strapi.entityService.create(
      "api::reservation.reservation",
      {
        data: {
          type: normalizedType,
          status: "pending",
          message: data.message || null,
          requestedDate: new Date().toISOString(),
          visitDate,
          visitTime,
          startDate,
          endDate,
          numberOfMonths,
          paymentStatus: normalizedType === "booking" ? "unpaid" : "not_required",
          paymentCurrency: DEFAULT_PAYMENT_CURRENCY || "tnd",
          student: student.id,
          logement: logement.id,
        },
        populate: RESERVATION_POPULATE,
      }
    );

    await createOrActivateChat(userId, logement.id);

    try {
      await firebaseAdmin.writeReservation(
        reservation.id,
        buildReservationFirestorePayload(reservation, {
          includeCreatedAt: true,
        })
      );
    } catch (error) {
      strapi.log.error(
        "Impossible d'écrire la réservation dans Firestore",
        error
      );
    }

    const notificationText = getCreateNotificationText(reservation.type);
    await notificationService.createNotification({
      userId: ownerUserId,
      title: notificationText.title,
      message: notificationText.message,
      type: "reservation_request",
      dataRefId: reservation.id,
      dataRefType: "reservation",
    });

    return reservation;
  },

  async getAvailableVisitSlots({ logementId, visitDate, preference }) {
    const logement = await getLogementById(logementId);
    assertLogementCanReceiveReservation(logement);
    const availability = resolveVisitAvailability(logement);
    if (!availability.enabled) {
      throw new Error("Les visites sont désactivées pour ce logement");
    }

    const normalizedVisitDay = normalizeVisitRequestDate(visitDate);
    const takenSlots = await listTakenVisitSlots({
      logementId: logement.id,
      visitDate: normalizedVisitDay.dateOnly,
    });

    const now = new Date();
    const isToday = normalizedVisitDay.dateOnly === now.toISOString().slice(0, 10);
    const nowMinutes = now.getUTCHours() * 60 + now.getUTCMinutes();

    const allSlots = buildAllowedVisitSlots(availability);
    const availableSlots = allSlots.filter((slot) => {
      if (takenSlots.has(slot)) return false;
      const parsed = parseMinutesFromSlot(slot);
      if (isToday && parsed.total <= nowMinutes) return false;
      return true;
    });

    const preferenceWindow = getPreferenceWindow(preference);

    let recommendedSlot = null;
    if (availableSlots.length > 0) {
      if (preferenceWindow) {
        const inWindow = availableSlots.filter((slot) => {
          const parsed = parseMinutesFromSlot(slot);
          return parsed.total >= preferenceWindow.start && parsed.total <= preferenceWindow.end;
        });
        const candidateList = inWindow.length ? inWindow : availableSlots;
        recommendedSlot = candidateList.reduce((best, current) => {
          const bestMinutes = parseMinutesFromSlot(best).total;
          const currentMinutes = parseMinutesFromSlot(current).total;
          const bestDistance = Math.abs(bestMinutes - preferenceWindow.anchor);
          const currentDistance = Math.abs(
            currentMinutes - preferenceWindow.anchor
          );
          return currentDistance < bestDistance ? current : best;
        });
      } else {
        recommendedSlot = availableSlots.first;
      }
    }

    return {
      logementId: Number(logement.id),
      visitDate: normalizedVisitDay.dateOnly,
      preference: preference ? String(preference) : null,
      availableSlots,
      recommendedSlot,
      recommendationReason: recommendedSlot
          ? "Créneau recommandé car il est disponible et proche de ton choix."
          : "Aucun créneau disponible pour cette date.",
      visitAvailability: {
        startTime: availability.startTime,
        endTime: availability.endTime,
        slotDurationMinutes: availability.slotDurationMinutes,
      },
    };
  },

  async getMyReservations(userId, query = {}) {
    const student = await getEtudiantByUserId(userId);
    const where = buildReservationQuery({ student: student.id }, query);
    const { page, pageSize, start } = buildPagination(query);
    const orderBy = buildSort(query);

    const data = await strapi.db.query("api::reservation.reservation").findMany({
      where,
      populate: RESERVATION_POPULATE,
      orderBy,
      start,
      limit: pageSize,
    });

    const total = await strapi.db.query("api::reservation.reservation").count({
      where,
    });

    return {
      data,
      meta: {
        pagination: {
          page,
          pageSize,
          pageCount: Math.ceil(total / pageSize),
          total,
        },
      },
    };
  },

  async getOwnerReservations(userId, query = {}) {
    const owner = await getOwnerByUserId(userId);
    const where = buildReservationQuery({ logement: { owner: owner.id } }, query);
    const { page, pageSize, start } = buildPagination(query);
    const orderBy = buildSort(query);

    const data = await strapi.db.query("api::reservation.reservation").findMany({
      where,
      populate: RESERVATION_POPULATE,
      orderBy,
      start,
      limit: pageSize,
    });

    const total = await strapi.db.query("api::reservation.reservation").count({
      where,
    });

    return {
      data,
      meta: {
        pagination: {
          page,
          pageSize,
          pageCount: Math.ceil(total / pageSize),
          total,
        },
      },
    };
  },

  async getReservation(userId, reservationId) {
    const reservation = await getReservationById(reservationId);

    if (
      Number(reservation.student?.user?.id) !== Number(userId) &&
      Number(reservation.logement?.owner?.user?.id) !== Number(userId)
    ) {
      throw new Error("Accès refusé à cette réservation");
    }

    return reservation;
  },

  async update(userId, reservationId, data) {
    const reservation = await getReservationById(reservationId);
    const student = await getEtudiantByUserId(userId);

    if (Number(reservation.student.id) !== Number(student.id)) {
      throw new Error("Vous ne pouvez pas modifier cette réservation");
    }

    if (reservation.status !== "pending") {
      throw new Error("Seules les réservations en attente peuvent être modifiées");
    }

    const updateData = {};

    if (data.message !== undefined) {
      updateData.message = data.message;
    }

    if (reservation.type === "visit") {
      const hasVisitDateUpdate = data.visitDate !== undefined;
      const hasVisitTimeUpdate = data.visitTime !== undefined;
      if (hasVisitDateUpdate || hasVisitTimeUpdate) {
        const logement = await getLogementById(reservation.logement.id);
        const availability = resolveVisitAvailability(logement);

        if (!availability.enabled) {
          throw new Error("Les visites sont désactivées pour ce logement");
        }

        const currentVisit = reservation.visitDate
          ? new Date(reservation.visitDate)
          : null;
        const baseDate = hasVisitDateUpdate
          ? data.visitDate
          : currentVisit?.toISOString();
        const normalizedVisitDay = normalizeVisitRequestDate(baseDate);

        const currentTimeText = reservation.visitTime
          ? String(reservation.visitTime)
          : currentVisit
          ? `${String(currentVisit.getUTCHours()).padStart(2, "0")}:${String(currentVisit.getUTCMinutes()).padStart(2, "0")}`
          : "";
        const rawNextTime = hasVisitTimeUpdate ? data.visitTime : currentTimeText;
        const parsedSlot = parseMinutesFromSlot(rawNextTime);
        assertVisitTimeAllowed({ parsedSlot, availability });

        const hasVisitConflict = await findVisitConflict({
          logementId: reservation.logement.id,
          visitDate: normalizedVisitDay.dateOnly,
          visitTime: parsedSlot.text,
          excludeReservationId: reservation.id,
        });

        if (hasVisitConflict) {
          throw new Error("Ce créneau est déjà pris. Choisis un autre horaire.");
        }

        updateData.visitTime = parsedSlot.text;
        updateData.visitDate = buildVisitDateTimeIso(
          normalizedVisitDay.dateOnly,
          parsedSlot.text
        );
      }
    }

    if (reservation.type === "booking") {
      if (data.startDate !== undefined) {
        updateData.startDate = data.startDate
          ? normalizeDate(data.startDate, "date")
          : null;
      }

      if (data.endDate !== undefined) {
        updateData.endDate = data.endDate
          ? normalizeDate(data.endDate, "date")
          : null;
      }

      if (data.numberOfMonths !== undefined) {
        updateData.numberOfMonths = data.numberOfMonths
          ? Number(data.numberOfMonths)
          : null;
      }

      const startDate = updateData.startDate || reservation.startDate;
      const endDate = updateData.endDate || reservation.endDate;

      if (!startDate || !endDate) {
        throw new Error("startDate et endDate sont requis pour une réservation");
      }

      if (startDate > endDate) {
        throw new Error("La date de début doit précéder la date de fin");
      }

      const hasConflict = await findBookingConflict(
        reservation.logement.id,
        startDate,
        endDate,
        reservation.id
      );
      if (hasConflict) {
        throw new Error("Ce logement est déjà réservé sur cette période");
      }
    }

    if (!Object.keys(updateData).length) {
      throw new Error("Aucune donnée de mise à jour fournie");
    }

    const updatedReservation = await strapi.entityService.update(
      "api::reservation.reservation",
      Number(reservationId),
      {
        data: updateData,
        populate: RESERVATION_POPULATE,
      }
    );

    try {
      await firebaseAdmin.writeReservation(
        updatedReservation.id,
        buildReservationFirestorePayload(updatedReservation)
      );
    } catch (error) {
      strapi.log.error(
        "Impossible d'actualiser la réservation dans Firestore",
        error
      );
    }

    return updatedReservation;
  },

  async cancel(userId, reservationId) {
    const reservation = await getReservationById(reservationId);
    const student = await getEtudiantByUserId(userId);

    if (Number(reservation.student.id) !== Number(student.id)) {
      throw new Error("Vous ne pouvez pas annuler cette demande");
    }

    if (reservation.status === "completed") {
      throw new Error("Une réservation complétée ne peut pas être annulée");
    }

    const updatedReservation = await strapi.entityService.update(
      "api::reservation.reservation",
      Number(reservationId),
      {
        data: {
          status: "cancelled",
        },
        populate: RESERVATION_POPULATE,
      }
    );

    const ownerUserId = updatedReservation.logement?.owner?.user?.id;
    const studentUserId = updatedReservation.student?.user?.id;
    const conversation = await conversationService.createConversation(
      { id: studentUserId },
      { logementId: updatedReservation.logement.id }
    );

    if (conversation && ownerUserId && studentUserId) {
      await disableConversationForBoth(
        conversation,
        studentUserId,
        ownerUserId
      );
    }

    if (ownerUserId) {
      const notificationText = getCancelNotificationText(updatedReservation.type);
      await notificationService.createNotification({
        userId: ownerUserId,
        title: notificationText.title,
        message: notificationText.message,
        type: "reservation_response",
        dataRefId: updatedReservation.id,
        dataRefType: "reservation",
      });
    }

    try {
      await firebaseAdmin.writeReservation(
        updatedReservation.id,
        buildReservationFirestorePayload(updatedReservation)
      );
    } catch (error) {
      strapi.log.error(
        "Impossible d'actualiser la réservation annulée dans Firestore",
        error
      );
    }

    return updatedReservation;
  },

  async getMyBookings(userId, query = {}) {
    const student = await getEtudiantByUserId(userId);
    const where = buildReservationQuery(
      { student: student.id, type: "booking" },
      query
    );
    const { page, pageSize, start } = buildPagination(query);
    const orderBy = buildSort(query);

    const data = await strapi.db.query("api::reservation.reservation").findMany({
      where,
      populate: RESERVATION_POPULATE,
      orderBy,
      start,
      limit: pageSize,
    });

    const total = await strapi.db.query("api::reservation.reservation").count({
      where,
    });

    return {
      data,
      meta: {
        pagination: {
          page,
          pageSize,
          pageCount: Math.ceil(total / pageSize),
          total,
        },
      },
    };
  },

  async ownerCancel(userId, reservationId, data = {}) {
    const owner = await getOwnerByUserId(userId);
    const reservation = await getReservationById(reservationId);
    const logement = await getLogementById(reservation.logement.id);
    const ownerUserId = logement.owner?.user?.id;

    if (Number(ownerUserId) !== Number(owner.user.id)) {
      throw new Error("Vous ne pouvez pas annuler cette réservation");
    }

    if (reservation.status === "completed") {
      throw new Error("Une réservation complétée ne peut pas être annulée");
    }

    if (reservation.status === "cancelled") {
      throw new Error("Cette réservation est déjà annulée");
    }

    const updatedReservation = await strapi.entityService.update(
      "api::reservation.reservation",
      Number(reservationId),
      {
        data: {
          status: "cancelled",
          ownerResponseMessage: data.ownerResponseMessage || null,
        },
        populate: RESERVATION_POPULATE,
      }
    );

    const studentUserId = updatedReservation.student?.user?.id;
    if (studentUserId) {
      const notificationText = getOwnerCancelNotificationText(
        updatedReservation.type
      );
      await notificationService.createNotification({
        userId: studentUserId,
        title: notificationText.title,
        message: notificationText.message,
        type: "reservation_response",
        dataRefId: updatedReservation.id,
        dataRefType: "reservation",
      });
    }

    try {
      await firebaseAdmin.writeReservation(
        updatedReservation.id,
        buildReservationFirestorePayload(updatedReservation)
      );
    } catch (error) {
      strapi.log.error(
        "Impossible d'actualiser la réservation annulée par le propriétaire dans Firestore",
        error
      );
    }

    const conversation = await conversationService.createConversation(
      { id: studentUserId },
      { logementId: updatedReservation.logement.id }
    );
    if (conversation && ownerUserId && studentUserId) {
      await disableConversationForBoth(
        conversation,
        studentUserId,
        ownerUserId
      );
    }

    return updatedReservation;
  },

  async respond(userId, reservationId, data = {}) {
    if (!data?.status || !["accepted", "rejected", "completed"].includes(data.status)) {
      throw new Error("Le statut doit être accepted, rejected ou completed");
    }

    if (data.status === "accepted") {
      return await this.accept(userId, reservationId, data);
    }

    if (data.status === "rejected") {
      return await this.refuse(userId, reservationId, data);
    }

    return await this.complete(userId, reservationId);
  },

  async accept(userId, reservationId, data = {}) {
    const owner = await getOwnerByUserId(userId);
    const reservation = await getReservationById(reservationId);
    const logement = await getLogementById(reservation.logement.id);
    const ownerUserId = logement.owner?.user?.id;

    if (Number(ownerUserId) !== Number(owner.user.id)) {
      throw new Error("Vous ne pouvez pas accepter cette réservation");
    }

    if (reservation.status !== "pending") {
      throw new Error("Seules les réservations en attente peuvent être acceptées");
    }

    if (reservation.type === "booking") {
      const startDate = reservation.startDate;
      const endDate = reservation.endDate;

      if (startDate || endDate) {
        if (!startDate || !endDate) {
          throw new Error("Dates de réservation invalides");
        }

        const hasConflict = await findBookingConflict(
          reservation.logement.id,
          startDate,
          endDate,
          reservation.id
        );
        if (hasConflict) {
          throw new Error("Ce logement est déjà réservé sur cette période");
        }
      }
    }

    const updatedReservation = await strapi.entityService.update(
      "api::reservation.reservation",
      Number(reservationId),
      {
        data: {
          status: "accepted",
          ownerResponseMessage: data.ownerResponseMessage || null,
        },
        populate: RESERVATION_POPULATE,
      }
    );

    const studentUserId = updatedReservation.student?.user?.id;
    if (studentUserId) {
      const notificationText = getOwnerResponseNotificationText(
        updatedReservation.type,
        updatedReservation.status
      );
      await notificationService.createNotification({
        userId: studentUserId,
        title: notificationText.title,
        message: notificationText.message,
        type: "reservation_response",
        dataRefId: updatedReservation.id,
        dataRefType: "reservation",
      });
    }

    try {
      await firebaseAdmin.writeReservation(
        updatedReservation.id,
        buildReservationFirestorePayload(updatedReservation)
      );
    } catch (error) {
      strapi.log.error(
        "Impossible d'actualiser la réservation acceptée dans Firestore",
        error
      );
    }

    const conversation = await createOrActivateChat(
      studentUserId,
      reservation.logement.id
    );
    if (conversation && ownerUserId && studentUserId) {
      await restoreConversation(conversation, studentUserId, ownerUserId);
    }

    return updatedReservation;
  },

  async refuse(userId, reservationId, data = {}) {
    const owner = await getOwnerByUserId(userId);
    const reservation = await getReservationById(reservationId);
    const logement = await getLogementById(reservation.logement.id);
    const ownerUserId = logement.owner?.user?.id;

    if (Number(ownerUserId) !== Number(owner.user.id)) {
      throw new Error("Vous ne pouvez pas refuser cette réservation");
    }

    if (reservation.status !== "pending") {
      throw new Error("Seules les réservations en attente peuvent être refusées");
    }

    const updatedReservation = await strapi.entityService.update(
      "api::reservation.reservation",
      Number(reservationId),
      {
        data: {
          status: "rejected",
          ownerResponseMessage: data.ownerResponseMessage || null,
        },
        populate: RESERVATION_POPULATE,
      }
    );

    const studentUserId = updatedReservation.student?.user?.id;
    if (studentUserId) {
      const notificationText = getOwnerResponseNotificationText(
        updatedReservation.type,
        "rejected"
      );
      await notificationService.createNotification({
        userId: studentUserId,
        title: notificationText.title,
        message: notificationText.message,
        type: "reservation_response",
        dataRefId: updatedReservation.id,
        dataRefType: "reservation",
      });
    }

    try {
      await firebaseAdmin.writeReservation(
        updatedReservation.id,
        buildReservationFirestorePayload(updatedReservation)
      );
    } catch (error) {
      strapi.log.error(
        "Impossible d'actualiser la réservation refusée dans Firestore",
        error
      );
    }

    const conversation = await conversationService.createConversation(
      { id: studentUserId },
      { logementId: reservation.logement.id }
    );
    if (conversation && ownerUserId && studentUserId) {
      await disableConversationForBoth(
        conversation,
        studentUserId,
        ownerUserId
      );
    }

    return updatedReservation;
  },

  async proposeVisitTime(userId, reservationId, data = {}) {
    const owner = await getOwnerByUserId(userId);
    const reservation = await getReservationById(reservationId);

    if (reservation.type !== "visit") {
      throw new Error("La proposition d'horaire est réservée aux visites");
    }

    if (reservation.status !== "pending") {
      throw new Error(
        "Seules les demandes de visite en attente peuvent être modifiées"
      );
    }

    const logement = await getLogementById(reservation.logement.id);
    const ownerUserId = logement.owner?.user?.id;

    if (Number(ownerUserId) !== Number(owner.user.id)) {
      throw new Error("Vous ne pouvez pas modifier cette demande de visite");
    }

    const availability = resolveVisitAvailability(logement);
    if (!availability.enabled) {
      throw new Error("Les visites sont désactivées pour ce logement");
    }

    const normalizedVisitDay = normalizeVisitRequestDate(data?.visitDate);
    const parsedSlot = parseMinutesFromSlot(data?.visitTime);
    assertVisitTimeAllowed({ parsedSlot, availability });

    const hasVisitConflict = await findVisitConflict({
      logementId: logement.id,
      visitDate: normalizedVisitDay.dateOnly,
      visitTime: parsedSlot.text,
      excludeReservationId: reservation.id,
    });
    if (hasVisitConflict) {
      throw new Error("Ce créneau est déjà pris. Choisis un autre horaire.");
    }

    const ownerResponseMessage = String(data?.ownerResponseMessage || "").trim();
    const baseMessage = `Le propriétaire propose un autre horaire: ${normalizedVisitDay.dateOnly} à ${parsedSlot.text}.`;
    const mergedMessage = ownerResponseMessage
      ? `${baseMessage} ${ownerResponseMessage}`
      : baseMessage;

    const updatedReservation = await strapi.entityService.update(
      "api::reservation.reservation",
      Number(reservationId),
      {
        data: {
          visitTime: parsedSlot.text,
          visitDate: buildVisitDateTimeIso(
            normalizedVisitDay.dateOnly,
            parsedSlot.text
          ),
          status: "pending",
          ownerResponseMessage: mergedMessage,
        },
        populate: RESERVATION_POPULATE,
      }
    );

    const studentUserId = updatedReservation.student?.user?.id;
    if (studentUserId) {
      const notificationText = getOwnerResponseNotificationText(
        updatedReservation.type,
        "proposed"
      );
      await notificationService.createNotification({
        userId: studentUserId,
        title: notificationText.title,
        message:
          "Le propriétaire propose un autre créneau pour votre visite. Consultez le détail de la demande.",
        type: "reservation_response",
        dataRefId: updatedReservation.id,
        dataRefType: "reservation",
      });
    }

    try {
      await firebaseAdmin.writeReservation(
        updatedReservation.id,
        buildReservationFirestorePayload(updatedReservation)
      );
    } catch (error) {
      strapi.log.error(
        "Impossible d'actualiser la réservation proposée dans Firestore",
        error
      );
    }

    return updatedReservation;
  },

  async complete(userId, reservationId) {
    const owner = await getOwnerByUserId(userId);
    const reservation = await getReservationById(reservationId);
    const logement = await getLogementById(reservation.logement.id);
    const ownerUserId = logement.owner?.user?.id;

    if (Number(ownerUserId) !== Number(owner.user.id)) {
      throw new Error("Vous ne pouvez pas compléter cette réservation");
    }

    if (reservation.status !== "accepted") {
      throw new Error("Seules les réservations acceptées peuvent être complétées");
    }

    if (reservation.type === "booking" && reservation.paymentStatus !== "paid") {
      throw new Error("La réservation doit être payée avant d'être complétée");
    }

    const updatedReservation = await strapi.entityService.update(
      "api::reservation.reservation",
      Number(reservationId),
      {
        data: {
          status: "completed",
        },
        populate: RESERVATION_POPULATE,
      }
    );

    const studentUserId = updatedReservation.student?.user?.id;
    if (studentUserId) {
      const notificationText = getOwnerResponseNotificationText(
        updatedReservation.type,
        updatedReservation.status
      );
      await notificationService.createNotification({
        userId: studentUserId,
        title: notificationText.title,
        message: notificationText.message,
        type: "reservation_response",
        dataRefId: updatedReservation.id,
        dataRefType: "reservation",
      });
    }

    try {
      await firebaseAdmin.writeReservation(
        updatedReservation.id,
        buildReservationFirestorePayload(updatedReservation)
      );
    } catch (error) {
      strapi.log.error(
        "Impossible d'actualiser la réservation complétée dans Firestore",
        error
      );
    }

    const conversation = await conversationService.createConversation(
      { id: studentUserId },
      { logementId: reservation.logement.id }
    );
    if (conversation && ownerUserId && studentUserId) {
      await archiveConversationForBoth(
        conversation,
        studentUserId,
        ownerUserId
      );
    }

    return updatedReservation;
  },
};
