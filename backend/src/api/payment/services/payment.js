"use strict";

const crypto = require("crypto");
const dns = require("dns");
const notificationService = require("../../notification/services/notification");
const {
  getAdminScope,
  ensureAdminAccountIsActive,
} = require("../../../utils/admin-rbac");
const { normalizeZone, WILAYAS_BY_ZONE } = require("../../../utils/admin-zones");

const STRIPE_API_BASE = "https://api.stripe.com/v1";
const ZERO_DECIMAL_CURRENCIES = new Set([
  "bif",
  "clp",
  "djf",
  "gnf",
  "jpy",
  "kmf",
  "krw",
  "mga",
  "pyg",
  "rwf",
  "ugx",
  "vnd",
  "vuv",
  "xaf",
  "xof",
  "xpf",
]);

const RESERVATION_POPULATE = {
  student: {
    populate: ["user", "photo"],
  },
  logement: {
    populate: {
      owner: {
        populate: ["user"],
      },
      images: true,
    },
  },
};

const PAYMENT_ENTITY = "api::payment.payment";
const LOGEMENT_ENTITY = "api::logement.logement";
const OWNER_ENTITY = "api::owner.owner";

if (typeof dns.setDefaultResultOrder === "function") {
  try {
    dns.setDefaultResultOrder("ipv4first");
  } catch (error) {
    // Keep Stripe calls working even if this Node version does not accept the option.
  }
}

const PAYMENT_POPULATE = {
  owner: {
    populate: ["user"],
  },
  logement: {
    populate: {
      owner: {
        populate: ["user"],
      },
      images: true,
    },
  },
  reservation: {
    populate: RESERVATION_POPULATE,
  },
};

const getPaymentCurrency = () =>
  String(process.env.PAYMENT_CURRENCY || process.env.STRIPE_PAYMENT_CURRENCY || "tnd")
    .trim()
    .toLowerCase();

const getStripeCheckoutCurrency = (paymentCurrency) => {
  const configured = String(process.env.STRIPE_CHECKOUT_CURRENCY || "").trim().toLowerCase();
  if (configured) return configured;

  const normalizedPaymentCurrency = String(paymentCurrency || getPaymentCurrency())
    .trim()
    .toLowerCase();
  return normalizedPaymentCurrency === "tnd" ? "eur" : normalizedPaymentCurrency;
};

const getAdminScopeOrThrow = (actorUser) => {
  const scope = getAdminScope(actorUser || {});
  ensureAdminAccountIsActive(scope);
  return scope;
};

const isPaymentInAdminScope = (payment, scope) => {
  if (!scope || scope.isSuperAdmin) return true;
  if (!scope.zone) return false;

  const logement = payment?.logement || {};
  const logementZone = normalizeZone(logement.zone);
  if (logementZone) return logementZone === scope.zone;

  const fallbackWilayas = (WILAYAS_BY_ZONE[scope.zone] || []).map((item) =>
    String(item || "").trim().toLowerCase()
  );
  const wilaya = String(logement.wilaya || "").trim().toLowerCase();
  const city = String(logement.city || "").trim().toLowerCase();

  return fallbackWilayas.includes(wilaya) || fallbackWilayas.includes(city);
};

const getListingPaymentAmount = () =>
  parsePositiveAmount(
    process.env.OWNER_LISTING_PAYMENT_AMOUNT ||
      process.env.LISTING_PAYMENT_AMOUNT ||
      process.env.PUBLICATION_PAYMENT_AMOUNT ||
      "20"
  );

const getStripeSecretKey = () =>
  String(process.env.STRIPE_SECRET_KEY || process.env.STRIPE_API_KEY || "").trim();

const getPublicBackendUrl = () => {
  const configured = String(
    process.env.PUBLIC_BACKEND_URL || process.env.STRAPI_PUBLIC_URL || ""
  ).trim();
  if (configured) return configured.replace(/\/+$/, "");

  const port = process.env.PORT || "1337";
  return `http://localhost:${port}`;
};

const getCheckoutUrls = () => {
  const backendUrl = getPublicBackendUrl();
  return {
    successUrl:
      String(process.env.PAYMENT_SUCCESS_URL || "").trim() ||
      `${backendUrl}/api/payments/checkout/success?session_id={CHECKOUT_SESSION_ID}`,
    cancelUrl:
      String(process.env.PAYMENT_CANCEL_URL || "").trim() ||
      `${backendUrl}/api/payments/checkout/cancel?session_id={CHECKOUT_SESSION_ID}`,
  };
};

const parsePositiveAmount = (value) => {
  const amount = Number(value);
  if (!Number.isFinite(amount) || amount <= 0) {
    throw new Error("Montant de paiement invalide");
  }
  return Math.round((amount + Number.EPSILON) * 100) / 100;
};

const getStripeConversionRate = (sourceCurrency, targetCurrency) => {
  const source = String(sourceCurrency || "").trim().toUpperCase();
  const target = String(targetCurrency || "").trim().toUpperCase();
  if (!source || !target || source === target) return 1;

  const configured =
    process.env[`STRIPE_${source}_TO_${target}_RATE`] ||
    process.env[`${source}_TO_${target}_RATE`] ||
    (source === "TND" && target === "EUR" ? process.env.STRIPE_TND_TO_EUR_RATE : "");
  const fallback = source === "TND" && target === "EUR" ? "0.30" : "";
  const rate = configured || fallback;

  if (!rate) {
    throw new Error(`Taux de conversion ${source}->${target} manquant`);
  }

  return parsePositiveAmount(rate);
};

const getStripeChargeAmount = (amount, paymentCurrency) => {
  const displayAmount = parsePositiveAmount(amount);
  const displayCurrency = String(paymentCurrency || getPaymentCurrency()).trim().toLowerCase();
  const stripeCurrency = getStripeCheckoutCurrency(displayCurrency);
  const conversionRate = getStripeConversionRate(displayCurrency, stripeCurrency);

  return {
    displayAmount,
    displayCurrency,
    stripeAmount: parsePositiveAmount(displayAmount * conversionRate),
    stripeCurrency,
    conversionRate,
  };
};

const formatAmountLabel = (amount, currency) =>
  `${parsePositiveAmount(amount).toFixed(2)} ${String(currency || "").toUpperCase()}`;

const toStripeMinorAmount = (amount, currency) => {
  if (ZERO_DECIMAL_CURRENCIES.has(currency)) {
    return Math.round(amount);
  }
  return Math.round(amount * 100);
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

const getLogementById = async (logementId) => {
  const logement = await strapi.db.query(LOGEMENT_ENTITY).findOne({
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

const getOwnerByUserId = async (userId) => {
  const owner = await strapi.db.query(OWNER_ENTITY).findOne({
    where: { user: Number(userId) },
    populate: ["user"],
  });

  if (!owner) {
    throw new Error("Profil propriétaire introuvable");
  }

  return owner;
};

const getPaymentById = async (paymentId) => {
  const payment = await strapi.db.query(PAYMENT_ENTITY).findOne({
    where: { id: Number(paymentId) },
    populate: PAYMENT_POPULATE,
  });

  if (!payment) {
    throw new Error("Paiement introuvable");
  }

  return payment;
};

const getStudentUserId = (reservation) => {
  const user = reservation?.student?.user;
  return Number(user?.id || user || 0);
};

const getOwnerUserId = (reservation) => {
  const user = reservation?.logement?.owner?.user;
  return Number(user?.id || user || 0);
};

const getPaymentOwnerUserId = (payment) => {
  const user = payment?.owner?.user || payment?.logement?.owner?.user;
  return Number(user?.id || user || 0);
};

const assertOwnerOwnsPayment = (userId, payment) => {
  if (getPaymentOwnerUserId(payment) !== Number(userId)) {
    throw new Error("Vous ne pouvez pas payer ce logement");
  }
};

const assertStudentOwnsReservation = (userId, reservation) => {
  if (getStudentUserId(reservation) !== Number(userId)) {
    throw new Error("Vous ne pouvez pas payer cette réservation");
  }
};

const assertCanReadReservation = (userId, reservation) => {
  const currentUserId = Number(userId);
  if (
    getStudentUserId(reservation) !== currentUserId &&
    getOwnerUserId(reservation) !== currentUserId
  ) {
    throw new Error("Accès paiement refusé");
  }
};

const assertReservationCanBePaid = (reservation) => {
  if (reservation.type !== "booking") {
    throw new Error("Le paiement est disponible uniquement pour les réservations");
  }

  if (reservation.status !== "accepted") {
    throw new Error("Le propriétaire doit accepter la réservation avant le paiement");
  }

  if (reservation.paymentStatus === "paid") {
    throw new Error("Cette réservation est déjà payée");
  }
};

const calculateReservationAmount = (reservation) => {
  const monthlyPrice = parsePositiveAmount(reservation.logement?.price);
  const months = Math.max(Number(reservation.numberOfMonths) || 1, 1);
  return parsePositiveAmount(monthlyPrice * months);
};

const stripeRequest = async (path, options = {}) => {
  const secretKey = getStripeSecretKey();
  if (!secretKey) {
    throw new Error("STRIPE_SECRET_KEY est manquant dans la configuration backend");
  }

  const headers = {
    Authorization: `Bearer ${secretKey}`,
  };

  if (options.body) {
    headers["Content-Type"] = "application/x-www-form-urlencoded";
  }

  let response;
  try {
    response = await fetch(`${STRIPE_API_BASE}${path}`, {
      method: options.method || "GET",
      headers,
      body: options.body,
    });
  } catch (error) {
    const causeMessage =
      error?.cause?.message || error?.cause?.code || error?.message || "";
    strapi.log.error("Connexion Stripe impossible", {
      message: error?.message,
      cause: causeMessage,
      path,
    });
    throw new Error(
      causeMessage
        ? `Connexion Stripe impossible: ${causeMessage}`
        : "Connexion Stripe impossible. Vérifiez internet, DNS ou pare-feu du backend."
    );
  }

  const text = await response.text();
  const payload = text ? JSON.parse(text) : {};

  if (!response.ok) {
    throw new Error(
      payload?.error?.message || `Erreur Stripe (${response.status})`
    );
  }

  return payload;
};

const retrieveCheckoutSession = async (sessionId) => {
  const id = String(sessionId || "").trim();
  if (!id) {
    throw new Error("sessionId est requis");
  }
  return stripeRequest(`/checkout/sessions/${encodeURIComponent(id)}`);
};

const checkoutSessionUsesCurrentBackendUrl = (session) => {
  const backendUrl = getPublicBackendUrl();
  const urls = [session?.success_url, session?.cancel_url]
    .map((value) => String(value || "").trim())
    .filter(Boolean);
  return urls.every((url) => url.startsWith(backendUrl));
};

const buildCheckoutParams = ({
  reservation,
  amount,
  currency,
  userId,
  displayAmount = amount,
  displayCurrency = currency,
}) => {
  const { successUrl, cancelUrl } = getCheckoutUrls();
  const params = new URLSearchParams();
  const title = reservation.logement?.title || "Logement SmartStay";
  const unitAmount = toStripeMinorAmount(amount, currency);
  const description =
    String(displayCurrency).toLowerCase() === String(currency).toLowerCase()
      ? "Paiement sécurisé de la réservation"
      : `Paiement sécurisé de la réservation (${formatAmountLabel(displayAmount, displayCurrency)}, encaissé en ${formatAmountLabel(amount, currency)})`;

  params.append("mode", "payment");
  params.append("client_reference_id", String(reservation.id));
  params.append("success_url", successUrl);
  params.append("cancel_url", cancelUrl);
  params.append("locale", "fr");
  params.append("line_items[0][quantity]", "1");
  params.append("line_items[0][price_data][currency]", currency);
  params.append("line_items[0][price_data][unit_amount]", String(unitAmount));
  params.append(
    "line_items[0][price_data][product_data][name]",
    `Réservation SmartStay - ${title}`
  );
  params.append(
    "line_items[0][price_data][product_data][description]",
    description
  );
  params.append("metadata[reservationId]", String(reservation.id));
  params.append("metadata[userId]", String(userId));
  params.append("metadata[logementId]", String(reservation.logement?.id || ""));
  params.append("metadata[displayAmount]", String(displayAmount));
  params.append("metadata[displayCurrency]", String(displayCurrency));
  params.append("metadata[stripeAmount]", String(amount));
  params.append("metadata[stripeCurrency]", String(currency));
  params.append("payment_intent_data[metadata][reservationId]", String(reservation.id));
  params.append("payment_intent_data[metadata][userId]", String(userId));

  return params;
};

const buildListingCheckoutParams = ({
  payment,
  amount,
  currency,
  userId,
  displayAmount = amount,
  displayCurrency = currency,
}) => {
  const { successUrl, cancelUrl } = getCheckoutUrls();
  const params = new URLSearchParams();
  const logement = payment.logement || {};
  const title = logement.title || "Logement SmartStay";
  const unitAmount = toStripeMinorAmount(amount, currency);
  const description =
    String(displayCurrency).toLowerCase() === String(currency).toLowerCase()
      ? "Paiement sécurisé pour activer la publication du logement"
      : `Paiement sécurisé pour activer la publication (${formatAmountLabel(displayAmount, displayCurrency)}, encaissé en ${formatAmountLabel(amount, currency)})`;

  params.append("mode", "payment");
  params.append("client_reference_id", `payment:${payment.id}`);
  params.append("success_url", successUrl);
  params.append("cancel_url", cancelUrl);
  params.append("locale", "fr");
  params.append("line_items[0][quantity]", "1");
  params.append("line_items[0][price_data][currency]", currency);
  params.append("line_items[0][price_data][unit_amount]", String(unitAmount));
  params.append(
    "line_items[0][price_data][product_data][name]",
    `Frais de publication SmartStay - ${title}`
  );
  params.append(
    "line_items[0][price_data][product_data][description]",
    description
  );
  params.append("metadata[paymentId]", String(payment.id));
  params.append("metadata[paymentKind]", "listing_publication");
  params.append("metadata[logementId]", String(logement.id || ""));
  params.append("metadata[userId]", String(userId));
  params.append("metadata[displayAmount]", String(displayAmount));
  params.append("metadata[displayCurrency]", String(displayCurrency));
  params.append("metadata[stripeAmount]", String(amount));
  params.append("metadata[stripeCurrency]", String(currency));
  params.append("payment_intent_data[metadata][paymentId]", String(payment.id));
  params.append("payment_intent_data[metadata][paymentKind]", "listing_publication");
  params.append("payment_intent_data[metadata][logementId]", String(logement.id || ""));

  return params;
};

const updateReservationPayment = async (reservationId, data) =>
  strapi.entityService.update("api::reservation.reservation", Number(reservationId), {
    data,
    populate: RESERVATION_POPULATE,
  });

const updatePaymentRecord = async (paymentId, data) =>
  strapi.entityService.update(PAYMENT_ENTITY, Number(paymentId), {
    data,
    populate: PAYMENT_POPULATE,
  });

const updateLogementPublicationPaymentStatus = async (logementId, status) => {
  if (!logementId) return;
  await strapi.entityService.update(LOGEMENT_ENTITY, Number(logementId), {
    data: {
      publicationPaymentStatus: status,
    },
  });
};

const notifyOwnerPaymentReceived = async (reservation) => {
  const ownerUserId = getOwnerUserId(reservation);
  if (!ownerUserId) return;

  await notificationService.createNotification({
    userId: ownerUserId,
    title: "Paiement reçu",
    message: `Le paiement de la réservation ${reservation.logement?.title || "SmartStay"} a été confirmé.`,
    type: "reservation_response",
    dataRefId: reservation.id,
    dataRefType: "reservation",
  });
};

const notifyListingPaymentRequired = async (payment) => {
  const ownerUserId = getPaymentOwnerUserId(payment);
  if (!ownerUserId) return;

  await notificationService.createNotification({
    userId: ownerUserId,
    title: "Paiement requis",
    message: `Votre logement "${payment.logement?.title || "SmartStay"}" est validé. Payez les frais de publication pour finaliser l'activation.`,
    type: "PAYMENT_REQUIRED",
    priority: "high",
    dataRefId: payment.id,
    dataRefType: "payment",
  });
};

const notifyListingPaymentSucceeded = async (payment) => {
  const ownerUserId = getPaymentOwnerUserId(payment);
  if (!ownerUserId) return;

  await notificationService.createNotification({
    userId: ownerUserId,
    title: "Paiement confirmé",
    message: `Le paiement du logement "${payment.logement?.title || "SmartStay"}" a été confirmé. Votre publication est maintenant visible dans l'accueil.`,
    type: "PAYMENT_SUCCEEDED",
    dataRefId: payment.id,
    dataRefType: "payment",
  });
};

const notifyListingPaymentRejected = async (payment) => {
  const ownerUserId = getPaymentOwnerUserId(payment);
  if (!ownerUserId) return;

  await notificationService.createNotification({
    userId: ownerUserId,
    title: "Paiement refusé",
    message: payment.rejectionReason
      ? `Votre paiement a été refusé. Motif: ${payment.rejectionReason}`
      : "Votre paiement a été refusé par l'administration.",
    type: "PAYMENT_REJECTED",
    priority: "high",
    dataRefId: payment.id,
    dataRefType: "payment",
  });
};

const sanitizePayment = (reservation, extra = {}) => ({
  reservationId: reservation.id,
  status: reservation.paymentStatus || "unpaid",
  provider: reservation.paymentProvider || null,
  amount: reservation.paymentAmount ? Number(reservation.paymentAmount) : null,
  currency: reservation.paymentCurrency || getPaymentCurrency(),
  paidAt: reservation.paidAt || null,
  sessionId: reservation.paymentSessionId || extra.sessionId || null,
  checkoutUrl: extra.checkoutUrl || null,
});

const sanitizePaymentRecord = (payment, extra = {}) => {
  const owner = payment.owner || payment.logement?.owner || {};
  const ownerUser = owner.user || {};
  const logement = payment.logement || {};

  return {
    id: payment.id,
    kind: payment.kind || "listing_publication",
    status: payment.status || "pending",
    provider: payment.provider || "stripe",
    amount: payment.amount ? Number(payment.amount) : null,
    currency: payment.currency || getPaymentCurrency(),
    paidAt: payment.paidAt || null,
    rejectionReason: payment.rejectionReason || null,
    stripeCheckoutSessionId: payment.stripeCheckoutSessionId || extra.sessionId || null,
    stripePaymentIntentId: payment.stripePaymentIntentId || null,
    checkoutUrl: extra.checkoutUrl || null,
    logement: logement?.id
      ? {
          id: logement.id,
          title: logement.title || "Logement",
          city: logement.city || logement.location || null,
          publicationPaymentStatus: logement.publicationPaymentStatus || null,
        }
      : null,
    owner: owner?.id
      ? {
          id: owner.id,
          name:
            owner.agencyName ||
            ownerUser.username ||
            ownerUser.email ||
            "Propriétaire",
          email: ownerUser.email || null,
          userId: ownerUser.id || null,
        }
      : null,
  };
};

const markFromCheckoutSession = async (reservation, session) => {
  const sessionReservationId = Number(session?.metadata?.reservationId || 0);
  if (sessionReservationId !== Number(reservation.id)) {
    throw new Error("La session Stripe ne correspond pas à cette réservation");
  }

  const previousPaymentStatus = reservation.paymentStatus;
  let nextPaymentStatus = reservation.paymentStatus || "pending";

  if (session.payment_status === "paid") {
    nextPaymentStatus = "paid";
  } else if (session.status === "expired") {
    nextPaymentStatus = "cancelled";
  } else if (session.payment_status === "unpaid") {
    nextPaymentStatus = session.status === "open" ? "pending" : "unpaid";
  }

  const updatedReservation = await updateReservationPayment(reservation.id, {
    paymentStatus: nextPaymentStatus,
    paymentProvider: "stripe",
    paymentSessionId: session.id,
    paymentIntentId: session.payment_intent || reservation.paymentIntentId || null,
    paidAt:
      nextPaymentStatus === "paid"
        ? reservation.paidAt || new Date().toISOString()
        : reservation.paidAt || null,
  });

  if (nextPaymentStatus === "paid" && previousPaymentStatus !== "paid") {
    await notifyOwnerPaymentReceived(updatedReservation);
  }

  return sanitizePayment(updatedReservation);
};

const markPaymentRecordFromCheckoutSession = async (payment, session) => {
  const sessionPaymentId = Number(session?.metadata?.paymentId || 0);
  if (sessionPaymentId !== Number(payment.id)) {
    throw new Error("La session Stripe ne correspond pas à ce paiement");
  }

  const previousStatus = payment.status;
  let nextStatus = payment.status || "pending";
  if (session.payment_status === "paid") {
    nextStatus = "succeeded";
  } else if (session.status === "expired") {
    nextStatus = "cancelled";
  } else if (session.payment_status === "unpaid") {
    nextStatus = session.status === "open" ? "pending" : "failed";
  }

  const updatedPayment = await updatePaymentRecord(payment.id, {
    status: nextStatus,
    provider: "stripe",
    stripeCheckoutSessionId: session.id,
    stripePaymentIntentId:
      session.payment_intent || payment.stripePaymentIntentId || null,
    paidAt:
      nextStatus === "succeeded"
        ? payment.paidAt || new Date().toISOString()
        : payment.paidAt || null,
    metadata: {
      ...(payment.metadata || {}),
      stripeCheckoutStatus: session.status || null,
      stripePaymentStatus: session.payment_status || null,
    },
  });

  if (payment.logement?.id) {
    const logementStatus =
      nextStatus === "succeeded"
        ? "paid"
        : nextStatus === "rejected"
        ? "rejected"
        : nextStatus === "pending"
        ? "pending"
        : "failed";
    await updateLogementPublicationPaymentStatus(payment.logement.id, logementStatus);
  }

  if (nextStatus === "succeeded" && previousStatus !== "succeeded") {
    await notifyListingPaymentSucceeded(updatedPayment);
  }

  return sanitizePaymentRecord(updatedPayment);
};

const extractStripeHeader = (headers, name) => {
  const lowerName = name.toLowerCase();
  return (
    headers?.[name] ||
    headers?.[lowerName] ||
    headers?.[name.toUpperCase()] ||
    ""
  );
};

const verifyStripeSignature = (rawPayload, signatureHeader, secret) => {
  if (!signatureHeader) {
    throw new Error("Signature Stripe manquante");
  }

  const parts = String(signatureHeader)
    .split(",")
    .map((part) => part.split("=", 2))
    .filter((part) => part.length === 2);
  const timestamp = parts.find(([key]) => key === "t")?.[1];
  const signatures = parts
    .filter(([key]) => key === "v1")
    .map(([, value]) => value);

  if (!timestamp || signatures.length === 0) {
    throw new Error("Signature Stripe invalide");
  }

  const toleranceSeconds = Number(process.env.STRIPE_WEBHOOK_TOLERANCE_SECONDS) || 300;
  const now = Math.floor(Date.now() / 1000);
  if (Math.abs(now - Number(timestamp)) > toleranceSeconds) {
    throw new Error("Signature Stripe expirée");
  }

  const expected = crypto
    .createHmac("sha256", secret)
    .update(`${timestamp}.${rawPayload}`, "utf8")
    .digest("hex");

  const expectedBuffer = Buffer.from(expected, "hex");
  const isValid = signatures.some((signature) => {
    const signatureBuffer = Buffer.from(signature, "hex");
    return (
      signatureBuffer.length === expectedBuffer.length &&
      crypto.timingSafeEqual(signatureBuffer, expectedBuffer)
    );
  });

  if (!isValid) {
    throw new Error("Signature Stripe invalide");
  }
};

const htmlEscape = (value) =>
  String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");

module.exports = {
  async createListingPaymentForLogement(logementId) {
    const logement = await getLogementById(logementId);
    const ownerId = Number(logement.owner?.id || logement.owner || 0);
    if (!ownerId) {
      throw new Error("Propriétaire du logement introuvable");
    }

    const existing = await strapi.db.query(PAYMENT_ENTITY).findOne({
      where: {
        kind: "listing_publication",
        logement: Number(logement.id),
        status: { $in: ["pending", "succeeded"] },
      },
      populate: PAYMENT_POPULATE,
    });

    if (existing) {
      return existing;
    }

    const payment = await strapi.entityService.create(PAYMENT_ENTITY, {
      data: {
        kind: "listing_publication",
        amount: getListingPaymentAmount(),
        currency: getPaymentCurrency(),
        status: "pending",
        provider: "stripe",
        owner: ownerId,
        logement: logement.id,
        metadata: {
          source: "admin_logement_approval",
        },
      },
      populate: PAYMENT_POPULATE,
    });

    await updateLogementPublicationPaymentStatus(logement.id, "pending");
    await notifyListingPaymentRequired(payment);
    return payment;
  },

  async createListingCheckoutSession(userId, paymentId) {
    const payment = await getPaymentById(paymentId);
    assertOwnerOwnsPayment(userId, payment);

    if (payment.kind !== "listing_publication") {
      throw new Error("Ce paiement ne concerne pas une publication logement");
    }

    if (payment.status === "succeeded") {
      throw new Error("Ce paiement est déjà confirmé");
    }

    if (payment.status === "rejected") {
      throw new Error("Ce paiement a été refusé par l'administration");
    }

    if (payment.stripeCheckoutSessionId && payment.status === "pending") {
      try {
        const existingSession = await retrieveCheckoutSession(
          payment.stripeCheckoutSessionId
        );
        if (
          existingSession.status === "open" &&
          existingSession.url &&
          checkoutSessionUsesCurrentBackendUrl(existingSession)
        ) {
          return sanitizePaymentRecord(payment, {
            sessionId: existingSession.id,
            checkoutUrl: existingSession.url,
          });
        }
      } catch (error) {
        strapi.log.warn(
          "Session Stripe paiement logement inutilisable, création d'une nouvelle session",
          error
        );
      }
    }

    const amount = parsePositiveAmount(payment.amount || getListingPaymentAmount());
    const currency = String(payment.currency || getPaymentCurrency()).toLowerCase();
    const stripeCharge = getStripeChargeAmount(amount, currency);
    const params = buildListingCheckoutParams({
      payment,
      amount: stripeCharge.stripeAmount,
      currency: stripeCharge.stripeCurrency,
      userId,
      displayAmount: stripeCharge.displayAmount,
      displayCurrency: stripeCharge.displayCurrency,
    });
    const checkoutSession = await stripeRequest("/checkout/sessions", {
      method: "POST",
      body: params,
    });

    const updatedPayment = await updatePaymentRecord(payment.id, {
      status: "pending",
      provider: "stripe",
      amount,
      currency,
      stripeCheckoutSessionId: checkoutSession.id,
      stripePaymentIntentId: checkoutSession.payment_intent || null,
      metadata: {
        ...(payment.metadata || {}),
        stripeCheckoutAmount: stripeCharge.stripeAmount,
        stripeCheckoutCurrency: stripeCharge.stripeCurrency,
        stripeConversionRate: stripeCharge.conversionRate,
      },
    });

    return sanitizePaymentRecord(updatedPayment, {
      sessionId: checkoutSession.id,
      checkoutUrl: checkoutSession.url,
    });
  },

  async syncListingPayment(userId, paymentId, data = {}) {
    const payment = await getPaymentById(paymentId);
    assertOwnerOwnsPayment(userId, payment);
    const sessionId = data.sessionId || payment.stripeCheckoutSessionId;
    const checkoutSession = await retrieveCheckoutSession(sessionId);
    return markPaymentRecordFromCheckoutSession(payment, checkoutSession);
  },

  async listMyPayments(userId, query = {}) {
    const owner = await getOwnerByUserId(userId);
    const where = {
      owner: Number(owner.id),
      kind: "listing_publication",
    };
    if (query.status) {
      where.status = String(query.status).trim();
    }

    const payments = await strapi.db.query(PAYMENT_ENTITY).findMany({
      where,
      populate: PAYMENT_POPULATE,
      orderBy: { createdAt: "desc" },
      limit: 100,
    });

    return payments.map((payment) => sanitizePaymentRecord(payment));
  },

  async listAdminPayments(query = {}, options = {}) {
    const scope = getAdminScopeOrThrow(options.actorUser);
    const status = String(query.status || "").trim();
    const search = String(query.search || "").trim().toLowerCase();
    const page = Math.max(Number(query.page) || 1, 1);
    const pageSize = Math.min(Math.max(Number(query.pageSize) || 25, 1), 100);

    const where = { kind: "listing_publication" };
    if (status) {
      where.status = status;
    }

    const rawPayments = await strapi.db.query(PAYMENT_ENTITY).findMany({
      where,
      populate: PAYMENT_POPULATE,
      orderBy: { createdAt: "desc" },
      limit: 500,
      start: 0,
    });

    const scopedPayments = rawPayments.filter((payment) =>
      isPaymentInAdminScope(payment, scope)
    );

    const filtered = search
      ? scopedPayments.filter((payment) => {
          const logementTitle = payment.logement?.title || "";
          const ownerName =
            payment.owner?.agencyName ||
            payment.owner?.user?.username ||
            payment.owner?.user?.email ||
            "";
          return `${logementTitle} ${ownerName}`.toLowerCase().includes(search);
        })
      : scopedPayments;

    const total = filtered.length;
    const pageItems = search
      ? filtered.slice((page - 1) * pageSize, page * pageSize)
      : filtered.slice((page - 1) * pageSize, page * pageSize);

    return {
      data: pageItems.map((payment) => sanitizePaymentRecord(payment)),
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

  async rejectPayment(paymentId, reason, options = {}) {
    const trimmedReason = String(reason || "").trim();
    if (!trimmedReason) {
      throw new Error("Le motif de refus est obligatoire");
    }

    const payment = await getPaymentById(paymentId);
    const scope = getAdminScopeOrThrow(options.actorUser);
    if (!isPaymentInAdminScope(payment, scope)) {
      throw new Error("Action interdite hors de votre zone");
    }

    if (payment.status === "succeeded") {
      throw new Error("Un paiement confirmé ne peut pas être refusé");
    }

    const updatedPayment = await updatePaymentRecord(payment.id, {
      status: "rejected",
      rejectionReason: trimmedReason,
    });

    if (payment.logement?.id) {
      await updateLogementPublicationPaymentStatus(payment.logement.id, "rejected");
    }
    await notifyListingPaymentRejected(updatedPayment);
    return sanitizePaymentRecord(updatedPayment);
  },

  async rejectMyPayment(userId, paymentId, reason = "") {
    const payment = await getPaymentById(paymentId);
    assertOwnerOwnsPayment(userId, payment);

    if (payment.status === "succeeded") {
      throw new Error("Un paiement confirmé ne peut pas être refusé");
    }

    const rejectionReason =
      String(reason || "").trim() || "Le propriétaire a refusé de payer";
    const updatedPayment = await updatePaymentRecord(payment.id, {
      status: "rejected",
      rejectionReason,
    });

    if (payment.logement?.id) {
      await updateLogementPublicationPaymentStatus(payment.logement.id, "rejected");
    }

    return sanitizePaymentRecord(updatedPayment);
  },

  async createCheckoutSession(userId, reservationId) {
    const reservation = await getReservationById(reservationId);
    assertStudentOwnsReservation(userId, reservation);
    assertReservationCanBePaid(reservation);

    if (reservation.paymentSessionId && reservation.paymentStatus === "pending") {
      try {
        const existingSession = await retrieveCheckoutSession(reservation.paymentSessionId);
        if (
          existingSession.status === "open" &&
          existingSession.url &&
          checkoutSessionUsesCurrentBackendUrl(existingSession)
        ) {
          return sanitizePayment(reservation, {
            sessionId: existingSession.id,
            checkoutUrl: existingSession.url,
          });
        }
      } catch (error) {
        strapi.log.warn("Session Stripe existante inutilisable, création d'une nouvelle session", error);
      }
    }

    const amount = calculateReservationAmount(reservation);
    const currency = getPaymentCurrency();
    const stripeCharge = getStripeChargeAmount(amount, currency);
    const params = buildCheckoutParams({
      reservation,
      amount: stripeCharge.stripeAmount,
      currency: stripeCharge.stripeCurrency,
      userId,
      displayAmount: stripeCharge.displayAmount,
      displayCurrency: stripeCharge.displayCurrency,
    });
    const checkoutSession = await stripeRequest("/checkout/sessions", {
      method: "POST",
      body: params,
    });

    const updatedReservation = await updateReservationPayment(reservation.id, {
      paymentStatus: "pending",
      paymentProvider: "stripe",
      paymentCurrency: currency,
      paymentAmount: amount,
      paymentSessionId: checkoutSession.id,
      paymentIntentId: checkoutSession.payment_intent || null,
    });

    return sanitizePayment(updatedReservation, {
      sessionId: checkoutSession.id,
      checkoutUrl: checkoutSession.url,
    });
  },

  async syncCheckoutSession(userId, reservationId, data = {}) {
    const reservation = await getReservationById(reservationId);
    assertStudentOwnsReservation(userId, reservation);

    const sessionId = data.sessionId || reservation.paymentSessionId;
    const checkoutSession = await retrieveCheckoutSession(sessionId);
    return markFromCheckoutSession(reservation, checkoutSession);
  },

  async getPaymentStatus(userId, reservationId) {
    const reservation = await getReservationById(reservationId);
    assertCanReadReservation(userId, reservation);
    return sanitizePayment(reservation);
  },

  async handleStripeWebhook(headers, rawPayload, parsedPayload) {
    const webhookSecret = String(process.env.STRIPE_WEBHOOK_SECRET || "").trim();
    const signature = extractStripeHeader(headers, "stripe-signature");
    const rawText =
      typeof rawPayload === "string"
        ? rawPayload
        : Buffer.isBuffer(rawPayload)
        ? rawPayload.toString("utf8")
        : "";

    if (webhookSecret) {
      if (!rawText) {
        throw new Error(
          "Payload brut Stripe indisponible: configure le body parser pour exposer rawBody"
        );
      }
      verifyStripeSignature(rawText, signature, webhookSecret);
    }

    const event =
      parsedPayload ||
      (rawText ? JSON.parse(rawText) : null);

    if (!event?.type) {
      throw new Error("Événement Stripe invalide");
    }

    if (
      event.type === "checkout.session.completed" ||
      event.type === "checkout.session.async_payment_succeeded" ||
      event.type === "checkout.session.expired"
    ) {
      const session = event.data?.object;
      const paymentId = session?.metadata?.paymentId;
      const reservationId = session?.metadata?.reservationId;
      if (paymentId) {
        const payment = await getPaymentById(paymentId);
        await markPaymentRecordFromCheckoutSession(payment, session);
      } else if (reservationId) {
        const reservation = await getReservationById(reservationId);
        await markFromCheckoutSession(reservation, session);
      }
    }

    return { received: true };
  },

  async syncCheckoutSessionFromRedirect(sessionId) {
    const checkoutSession = await retrieveCheckoutSession(sessionId);
    const paymentId = checkoutSession?.metadata?.paymentId;
    const reservationId = checkoutSession?.metadata?.reservationId;

    if (paymentId) {
      const payment = await getPaymentById(paymentId);
      return {
        type: "listing_publication",
        data: await markPaymentRecordFromCheckoutSession(payment, checkoutSession),
      };
    }

    if (reservationId) {
      const reservation = await getReservationById(reservationId);
      return {
        type: "reservation",
        data: await markFromCheckoutSession(reservation, checkoutSession),
      };
    }

    throw new Error("Session Stripe sans référence paiement SmartStay");
  },

  renderCheckoutResult(kind, sessionId, options = {}) {
    const syncResult = options.syncResult || null;
    const syncError = options.syncError || null;
    const syncedStatus = String(syncResult?.data?.status || "").toLowerCase();
    const isConfirmed =
      syncedStatus === "succeeded" ||
      syncedStatus === "paid" ||
      syncResult?.data?.isPaid === true;

    const title =
      kind === "success"
        ? isConfirmed
          ? "Paiement confirmé"
          : "Paiement envoyé"
        : "Paiement annulé";
    const message =
      kind === "success"
        ? isConfirmed
          ? "Le paiement est confirmé. Tu peux revenir dans SmartStay et actualiser la page."
          : syncError
          ? "Le paiement est envoyé, mais SmartStay n'a pas pu synchroniser automatiquement. Reviens dans l'app et clique sur Actualiser."
          : "Tu peux revenir dans SmartStay et actualiser le statut du paiement."
        : "Aucun paiement n'a été confirmé. Tu peux relancer le paiement depuis SmartStay.";

    return `<!doctype html>
<html lang="fr">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${htmlEscape(title)}</title>
  <style>
    body { font-family: system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; margin: 0; min-height: 100vh; display: grid; place-items: center; background: #f8fafc; color: #111827; }
    main { width: min(520px, calc(100% - 32px)); background: #fff; border: 1px solid #e5e7eb; border-radius: 18px; padding: 28px; box-shadow: 0 18px 40px rgba(15, 23, 42, .08); }
    h1 { margin: 0 0 10px; font-size: 24px; }
    p { margin: 0; color: #4b5563; line-height: 1.5; }
    small { display: block; margin-top: 18px; color: #9ca3af; word-break: break-all; }
  </style>
</head>
<body>
  <main>
    <h1>${htmlEscape(title)}</h1>
    <p>${htmlEscape(message)}</p>
    ${sessionId ? `<small>Session: ${htmlEscape(sessionId)}</small>` : ""}
    ${syncError ? `<small>Sync: ${htmlEscape(syncError.message || syncError)}</small>` : ""}
  </main>
</body>
</html>`;
  },
};
