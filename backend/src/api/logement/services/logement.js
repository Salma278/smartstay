"use strict";

const axios = require("axios");
const fs = require("fs/promises");
const path = require("path");
const crypto = require("crypto");
const { deriveZoneFromGeo } = require("../../../utils/admin-zones");

const LOGEMENT_POPULATE = ["owner", "images", "favorites", "reviews"];
const PUBLICATION_ENTITY = "api::publication.publication";
const LOGEMENT_UPDATE_ENTITY = "api::logement-update.logement-update";
const USER_ENTITY = "plugin::users-permissions.user";
const RESERVATION_ENTITY = "api::reservation.reservation";
const NOTIFICATION_ENTITY = "api::notification.notification";
const APPROVED_LOGEMENT_STATUSES = ["approved", "APPROVED"];
const VISIBLE_PUBLICATION_PAYMENT_STATUSES = ["paid", "not_required"];
const OWNER_DELETE_REASONS = [
  "no_longer_renting",
  "price_changed",
  "already_occupied",
  "publication_issue",
  "recreate_listing",
  "other",
];
const OWNER_UPDATE_ALLOWED_FIELDS = [
  "title",
  "city",
  "location",
  "price",
  "details",
  "description",
];

const calculateDistance = (lat1, lon1, lat2, lon2) => {
  const toRad = (value) => (value * Math.PI) / 180;
  const R = 6371; // km

  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);

  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);

  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
};

const getCoordinatesFromAddress = async (address) => {
  try {
    if (!address || typeof address !== "string") {
      throw new Error("Adresse invalide");
    }

    const response = await axios.get(
      "https://nominatim.openstreetmap.org/search",
      {
        params: {
          q: address,
          format: "json",
          limit: 1,
        },
        headers: {
          "User-Agent": "strapi-logement-app/1.0",
        },
        timeout: 10000,
      }
    );

    if (
      !response.data ||
      !Array.isArray(response.data) ||
      response.data.length === 0
    ) {
      throw new Error("Adresse introuvable");
    }

    const result = response.data[0];
    const latitude = Number(result.lat);
    const longitude = Number(result.lon);

    if (Number.isNaN(latitude) || Number.isNaN(longitude)) {
      throw new Error("Coordonnées invalides retournées par OpenStreetMap");
    }

    return {
      latitude,
      longitude,
      osmDisplayName: result.display_name || null,
    };
  } catch (error) {
    if (
      error.message === "Adresse invalide" ||
      error.message === "Adresse introuvable"
    ) {
      throw error;
    }

    throw new Error("Erreur lors du géocodage OpenStreetMap");
  }
};

const enrichLocationCoordinates = async (data) => {
  if (!data || typeof data !== "object" || Array.isArray(data)) {
    return data;
  }

  const hasLocation =
    data.location !== undefined &&
    data.location !== null &&
    String(data.location).trim() !== "";

  const hasLatitude =
    data.latitude !== undefined &&
    data.latitude !== null &&
    data.latitude !== "";

  const hasLongitude =
    data.longitude !== undefined &&
    data.longitude !== null &&
    data.longitude !== "";

  if (hasLocation && (!hasLatitude || !hasLongitude)) {
    try {
      const coords = await getCoordinatesFromAddress(data.location);
      data.latitude = coords.latitude;
      data.longitude = coords.longitude;
    } catch (error) {
      // Do not block owner publication when geocoding fails.
      data.latitude = hasLatitude ? data.latitude : null;
      data.longitude = hasLongitude ? data.longitude : null;
    }
  }

  return data;
};

const enrichLogementCoordinatesIfMissing = async (logement = {}) => {
  if (!logement || typeof logement !== "object") return logement;

  const hasLatitude =
    logement.latitude !== undefined &&
    logement.latitude !== null &&
    logement.latitude !== "";
  const hasLongitude =
    logement.longitude !== undefined &&
    logement.longitude !== null &&
    logement.longitude !== "";

  if (hasLatitude && hasLongitude) {
    return logement;
  }

  const addressParts = [
    String(logement.address || "").trim(),
    String(logement.location || "").trim(),
    String(logement.city || "").trim(),
    "Tunisia",
  ].filter(Boolean);

  if (!addressParts.length) {
    return logement;
  }

  const lookupAddress = addressParts.join(", ");
  try {
    const coords = await getCoordinatesFromAddress(lookupAddress);
    const nextLatitude = Number(coords.latitude);
    const nextLongitude = Number(coords.longitude);
    if (!Number.isFinite(nextLatitude) || !Number.isFinite(nextLongitude)) {
      return logement;
    }

    try {
      if (Number(logement.id) > 0) {
        await strapi.entityService.update("api::logement.logement", Number(logement.id), {
          data: {
            latitude: nextLatitude,
            longitude: nextLongitude,
          },
        });
      }
    } catch (_) {
      // Best effort persistence only; keep runtime response enriched even if DB update fails.
    }

    return {
      ...logement,
      latitude: nextLatitude,
      longitude: nextLongitude,
    };
  } catch (_) {
    return logement;
  }
};

const enrichZoneFromLocation = (data = {}) => {
  const wilaya = String(data?.wilaya || "").trim().toLowerCase() || null;
  const zone =
    String(data?.zone || "").trim().toLowerCase() ||
    deriveZoneFromGeo({
      wilaya,
      city: data?.city,
      location: data?.location,
    });

  if (wilaya) data.wilaya = wilaya;
  if (zone) data.zone = zone;
  return data;
};

const getImageInputFromFiles = (files) => {
  if (!files) return null;

  return (
    files.images ||
    files.image ||
    files["files.images"] ||
    files["files.image"] ||
    files?.files?.images ||
    files?.files?.image ||
    null
  );
};

const normalizeFiles = (input) => {
  if (!input) return [];
  return Array.isArray(input) ? input : [input];
};

const uploadImagesForLogement = async (logementId, files) => {
  const imageInput = getImageInputFromFiles(files);
  const imageFiles = normalizeFiles(imageInput);

  if (!imageFiles.length) {
    return [];
  }

  return await strapi.plugin("upload").service("upload").upload({
    data: {
      refId: logementId,
      ref: "api::logement.logement",
      field: "images",
    },
    files: imageFiles,
  });
};

const uploadImagesForPublication = async (publicationId, files) => {
  const imageInput = getImageInputFromFiles(files);
  const imageFiles = normalizeFiles(imageInput);

  if (!imageFiles.length) {
    return [];
  }

  return await strapi.plugin("upload").service("upload").upload({
    data: {
      refId: publicationId,
      ref: PUBLICATION_ENTITY,
      field: "images",
    },
    files: imageFiles,
  });
};

const attachMediaFiles = async ({ fileIds, relatedId, relatedType, field }) => {
  if (!fileIds.length) return;

  for (let index = 0; index < fileIds.length; index += 1) {
    await strapi.db.connection("files_related_mph").insert({
      file_id: Number(fileIds[index]),
      related_id: Number(relatedId),
      related_type: relatedType,
      field,
      order: index + 1,
    });
  }
};

const createLocalMediaFromBase64 = async ({ buffer, fileName, mimeType }) => {
  const uploadsDir = path.join(strapi.dirs.app.root, "public", "uploads");
  await fs.mkdir(uploadsDir, { recursive: true });

  const safeBaseName = path
    .basename(fileName, path.extname(fileName))
    .replace(/[^a-zA-Z0-9_-]+/g, "_")
    .replace(/^_+|_+$/g, "") || "logement";
  const ext = path.extname(fileName) || ".png";
  const hash = `${safeBaseName}_${crypto.randomBytes(8).toString("hex")}`;
  const storedFileName = `${hash}${ext}`;
  const storedPath = path.join(uploadsDir, storedFileName);

  await fs.writeFile(storedPath, buffer);

  const now = new Date();
  const fileRecord = {
    document_id: crypto.randomUUID(),
    name: fileName,
    hash,
    ext,
    mime: mimeType,
    size: Number((buffer.length / 1000).toFixed(2)),
    url: `/uploads/${storedFileName}`,
    provider: "local",
    folder_path: "/",
    created_at: now,
    updated_at: now,
    published_at: now,
  };

  const insertResult = await strapi.db.connection("files").insert(fileRecord);
  const fileId = Array.isArray(insertResult) ? insertResult[0] : insertResult;

  return Number(fileId);
};

const uploadPublicationImagesFromBase64 = async (publicationId, imagesBase64) => {
  if (!Array.isArray(imagesBase64) || !imagesBase64.length) {
    return [];
  }

  const fileIds = [];
  for (const image of imagesBase64) {
    const imageBase64 = String(image?.imageBase64 || "").trim();
    if (!imageBase64) continue;

    const fileName = String(image?.fileName || "logement.png").trim() || "logement.png";
    const mimeType = String(image?.mimeType || "image/png").trim() || "image/png";
    const cleanedBase64 = imageBase64.replace(/^data:[^;]+;base64,/, "");
    const buffer = Buffer.from(cleanedBase64, "base64");

    if (!buffer.length) continue;

    const fileId = await createLocalMediaFromBase64({
      buffer,
      fileName,
      mimeType,
    });
    fileIds.push(fileId);
  }

  await attachMediaFiles({
    fileIds,
    relatedId: publicationId,
    relatedType: PUBLICATION_ENTITY,
    field: "images",
  });

  return fileIds;
};

const getOwnerByUser = async (userId) => {
  const owner = await strapi.db.query("api::owner.owner").findOne({
    where: { user: Number(userId) },
  });

  if (!owner) {
    throw new Error("Profil owner introuvable");
  }

  return owner;
};

const getLogementOwnedByUser = async (userId, logementId) => {
  const owner = await getOwnerByUser(userId);

  const logement = await strapi.db.query("api::logement.logement").findOne({
    where: { id: Number(logementId) },
    populate: ["owner", "images"],
  });

  if (!logement) {
    throw new Error("Logement introuvable");
  }

  if (!logement.owner || logement.owner.id !== owner.id) {
    throw new Error("Vous ne pouvez modifier que vos logements");
  }

  return { owner, logement };
};

const normalizeFilterDate = (value, label) => {
  if (value === undefined || value === null || String(value).trim() === "") {
    return null;
  }

  const date = new Date(value);
  if (Number.isNaN(date.getTime())) {
    throw new Error(`${label} invalide.`);
  }

  return date.toISOString().slice(0, 10);
};

const normalizeDeleteReasonPayload = (payload = {}) => {
  const reason = String(payload?.reason || "")
    .trim()
    .toLowerCase();
  const customReason = String(payload?.customReason || "").trim();

  if (!OWNER_DELETE_REASONS.includes(reason)) {
    throw new Error("Raison de suppression invalide");
  }
  if (reason === "other" && !customReason) {
    throw new Error("Le champ customReason est obligatoire pour la raison 'Autre'");
  }

  return {
    reason,
    customReason: customReason || null,
  };
};

const normalizeUpdatePayload = (payload = {}) => {
  const normalized = {};

  for (const field of OWNER_UPDATE_ALLOWED_FIELDS) {
    if (!Object.prototype.hasOwnProperty.call(payload, field)) {
      continue;
    }

    if (field === "price") {
      const rawPrice = payload[field];
      if (rawPrice === null || rawPrice === undefined || rawPrice === "") {
        throw new Error("Le prix est obligatoire");
      }
      const parsed = Number(rawPrice);
      if (Number.isNaN(parsed) || parsed <= 0) {
        throw new Error("Prix invalide");
      }
      normalized.price = parsed;
      continue;
    }

    const value = String(payload[field] ?? "").trim();
    if (field === "title" || field === "city") {
      if (!value) {
        throw new Error(
          field === "title" ? "Le titre est obligatoire" : "La ville est obligatoire"
        );
      }
    }
    if (field === "details") {
      if (!["studio", "appartement", "colocation"].includes(value.toLowerCase())) {
        throw new Error("Type de logement invalide");
      }
      normalized.details = value.toLowerCase();
      continue;
    }
    normalized[field] = value;
  }

  return normalized;
};

const normalizeImagesBase64Payload = (payload = {}) => {
  const rawImages = Array.isArray(payload?.imagesBase64) ? payload.imagesBase64 : [];
  const normalized = [];

  for (const image of rawImages) {
    const imageBase64 = String(image?.imageBase64 || "").trim();
    if (!imageBase64) continue;
    normalized.push({
      fileName: String(image?.fileName || "logement.png").trim() || "logement.png",
      mimeType: String(image?.mimeType || "image/png").trim() || "image/png",
      imageBase64,
    });
  }

  return normalized;
};

const normalizeText = (value = "") =>
  String(value || "")
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "");

const computeAverageRating = (reviews = []) => {
  if (!Array.isArray(reviews) || reviews.length === 0) return null;
  const values = reviews
    .map((r) => Number(r?.rating))
    .filter((n) => Number.isFinite(n) && n > 0);
  if (!values.length) return null;
  const avg = values.reduce((sum, n) => sum + n, 0) / values.length;
  return Number(avg.toFixed(1));
};

const buildSmartRelevance = (logement = {}, smart = {}) => {
  const city = normalizeText(logement.city || logement.location || logement.address || "");
  const targetCity = normalizeText(smart.location || "");
  const logementType = normalizeText(logement.details || "");
  const targetType = normalizeText(smart.details || "");
  const price = Number(logement.price);
  const maxPrice = smart.maxPrice !== undefined && smart.maxPrice !== null
    ? Number(smart.maxPrice)
    : null;
  const amenities = Array.isArray(logement.amenities)
    ? logement.amenities.map((a) => normalizeText(a))
    : [];
  const avgRating = computeAverageRating(logement.reviews || []);

  let score = 0;
  const reasons = [];

  if (targetCity && city.includes(targetCity)) {
    score += 30;
    reasons.push("نفس المدينة");
  }
  if (Number.isFinite(maxPrice) && Number.isFinite(price)) {
    if (price <= maxPrice) {
      score += 25;
      reasons.push("budget مناسب");
    }
  }
  if (targetType && logementType && logementType.includes(targetType)) {
    score += 20;
    reasons.push("النوع مناسب");
  }

  let amenityPoints = 0;
  if (smart.wifi && amenities.includes("wifi")) {
    amenityPoints += 5;
    reasons.push("wifi");
  }
  if (smart.furnished && (logement.isFurnished === true || amenities.includes("meuble"))) {
    amenityPoints += 5;
    reasons.push("meublé");
  }
  if (smart.nearUniversity && Number.isFinite(Number(logement.campusDistanceKm))) {
    if (Number(logement.campusDistanceKm) <= 2) {
      amenityPoints += 5;
      reasons.push("قريب للجامعة");
    }
  }
  if (smart.transport && (amenities.includes("transport") || amenities.includes("bus"))) {
    amenityPoints += 3;
    reasons.push("transport");
  }
  if (smart.calme && amenities.includes("calme")) {
    amenityPoints += 2;
    reasons.push("calme");
  }
  score += amenityPoints;

  if (avgRating !== null) {
    score += Math.min(10, Math.round((avgRating / 5) * 10));
    reasons.push(`rating ${avgRating}/5`);
  }

  const relevanceScore = Math.max(0, Math.min(100, Math.round(score)));
  const shortReason = reasons.length
    ? reasons.slice(0, 3).join("، ")
    : "compatible globalement";

  return {
    relevanceScore,
    shortReason,
    averageRating: avgRating,
  };
};

const normalizeOptionToken = (value = "") =>
  normalizeText(String(value || ""))
    .replace(/\s+/g, " ")
    .trim();

const hasActiveReservations = async (logementId) => {
  const today = new Date().toISOString().slice(0, 10);
  const activeCount = await strapi.db.query(RESERVATION_ENTITY).count({
    where: {
      logement: Number(logementId),
      status: { $in: ["pending", "accepted"] },
      $or: [{ endDate: { $null: true } }, { endDate: { $gte: today } }],
    },
  });

  return Number(activeCount || 0) > 0;
};

const listLogementReviewers = async (zone) => {
  const normalizedZone = String(zone || "")
    .trim()
    .toLowerCase();

  const reviewers = await strapi.db.query(USER_ENTITY).findMany({
    where: {
      blocked: false,
      admin_status: "active",
      $or: [
        { user_role: "super_admin" },
        { admin_role: "super_admin" },
        {
          $and: [
            { $or: [{ user_role: "admin" }, { admin_role: "admin" }] },
            { admin_zone: normalizedZone },
          ],
        },
      ],
    },
    select: ["id"],
    limit: 500,
  });

  return reviewers
    .map((item) => Number(item?.id || 0))
    .filter((id) => id > 0);
};

const notifyDeleteReviewers = async ({ logement, request }) => {
  const reviewerIds = await listLogementReviewers(request.zone || logement.zone);
  if (!reviewerIds.length) return;

  for (const userId of reviewerIds) {
    await strapi.entityService.create(NOTIFICATION_ENTITY, {
      data: {
        user: userId,
        title: "Nouvelle demande de suppression",
        message: `Demande de suppression pour "${logement.title || "Logement"}" en attente de validation.`,
        type: "system",
        priority: "high",
        dataRefId: Number(request.id),
        dataRefType: "logement_delete_request",
        isRead: false,
      },
    });
  }
};

const notifyUpdateReviewers = async ({ logement, request }) => {
  const reviewerIds = await listLogementReviewers(request.zone || logement.zone);
  if (!reviewerIds.length) return;

  for (const userId of reviewerIds) {
    await strapi.entityService.create(NOTIFICATION_ENTITY, {
      data: {
        user: userId,
        title: "Nouvelle demande de modification",
        message: `Demande de modification pour "${logement.title || "Logement"}" en attente de validation.`,
        type: "system",
        priority: "high",
        dataRefId: Number(request.id),
        dataRefType: "logement_update_request",
        isRead: false,
      },
    });
  }
};

const uploadImagesForUpdateRequest = async ({
  requestId,
  files = null,
  imagesBase64 = [],
}) => {
  const imageInput = getImageInputFromFiles(files);
  const imageFiles = normalizeFiles(imageInput);

  const uploadedFromFiles = imageFiles.length
    ? await strapi.plugin("upload").service("upload").upload({
        data: {
          refId: Number(requestId),
          ref: LOGEMENT_UPDATE_ENTITY,
          field: "newImage",
        },
        files: imageFiles,
      })
    : [];

  const uploadedFromBase64 = [];
  const normalizedBase64 = normalizeImagesBase64Payload({ imagesBase64 });
  for (const image of normalizedBase64) {
    const cleanedBase64 = image.imageBase64.replace(/^data:[^;]+;base64,/, "");
    const buffer = Buffer.from(cleanedBase64, "base64");
    if (!buffer.length) continue;

    const fileId = await createLocalMediaFromBase64({
      buffer,
      fileName: image.fileName,
      mimeType: image.mimeType,
    });

    const fileRecord = await strapi.db.connection("files").where({ id: Number(fileId) }).first();
    const fileUrl = String(fileRecord?.url || "").trim();
    if (!fileUrl) continue;

    uploadedFromBase64.push({
      id: Number(fileId),
      url: fileUrl,
    });
  }

  const normalizedFromFiles = (Array.isArray(uploadedFromFiles) ? uploadedFromFiles : [])
    .map((entry) => {
      const id = Number(entry?.id || 0);
      const url = String(entry?.url || "").trim();
      if (id <= 0 || !url) return null;
      return { id, url };
    })
    .filter((entry) => entry !== null);

  const normalizedFromBase64 = uploadedFromBase64
    .map((entry) => {
      const id = Number(entry?.id || 0);
      const url = String(entry?.url || "").trim();
      if (id <= 0 || !url) return null;
      return { id, url };
    })
    .filter((entry) => entry !== null);

  return [...normalizedFromFiles, ...normalizedFromBase64];
};

module.exports = {
  async find(params = {}) {
    const {
      search,
      location,
      details,
      minPrice,
      maxPrice,
      rooms,
      availableNow,
      startDate,
      endDate,
      sortBy,
      sortOrder,
      page = 1,
      pageSize = 10,
      minLat,
      maxLat,
      minLng,
      maxLng,
      lat,
      lng,
      radius,
      owner,
      roommateCount,
      maxDistance,
      preferredGender,
      smokingAllowed,
      amenities,
      houseRules,
      wifi,
      furnished,
      nearUniversity,
      transport,
      calme,
    } = params;

    const where = {};
    const andFilters = [];

    andFilters.push({ moderationStatus: { $in: APPROVED_LOGEMENT_STATUSES } });
    andFilters.push({
      publicationPaymentStatus: { $in: VISIBLE_PUBLICATION_PAYMENT_STATUSES },
    });

    if (search && String(search).trim() !== "") {
      andFilters.push({
        $or: [
          { title: { $containsi: search } },
          { location: { $containsi: search } },
          { address: { $containsi: search } },
          { city: { $containsi: search } },
          { description: { $containsi: search } },
        ],
      });
    }

    if (location && String(location).trim() !== "") {
      andFilters.push({
        $or: [
          { location: { $containsi: location } },
          { address: { $containsi: location } },
          { city: { $containsi: location } },
        ],
      });
    }

    if (details && String(details).trim() !== "") {
      const validDetails = ["studio", "colocation", "appartement", "chambre", "maison"];

      if (!validDetails.includes(details)) {
        throw new Error(
          "Type de logement invalide. Valeurs autorisées: studio, colocation, appartement, chambre, maison."
        );
      }

      andFilters.push({
        details: details,
      });
    }

    if (minPrice !== undefined || maxPrice !== undefined) {
      const priceFilter = {};

      if (minPrice !== undefined && minPrice !== "") {
        const parsedMinPrice = Number(minPrice);
        if (Number.isNaN(parsedMinPrice) || parsedMinPrice < 0) {
          throw new Error("minPrice invalide.");
        }
        priceFilter.$gte = parsedMinPrice;
      }

      if (maxPrice !== undefined && maxPrice !== "") {
        const parsedMaxPrice = Number(maxPrice);
        if (Number.isNaN(parsedMaxPrice) || parsedMaxPrice < 0) {
          throw new Error("maxPrice invalide.");
        }
        priceFilter.$lte = parsedMaxPrice;
      }

      if (
        priceFilter.$gte !== undefined &&
        priceFilter.$lte !== undefined &&
        priceFilter.$gte > priceFilter.$lte
      ) {
        throw new Error("minPrice ne doit pas dépasser maxPrice.");
      }

      andFilters.push({
        price: priceFilter,
      });
    }

    if (rooms !== undefined && rooms !== "") {
      const parsedRooms = Number(rooms);

      if (Number.isNaN(parsedRooms) || parsedRooms < 0) {
        throw new Error("rooms invalide.");
      }

      andFilters.push({
        rooms: { $gte: parsedRooms },
      });
    }

    if (roommateCount !== undefined && roommateCount !== "") {
      const parsedRoommateCount = Number(roommateCount);

      if (Number.isNaN(parsedRoommateCount) || parsedRoommateCount < 0) {
        throw new Error("roommateCount invalide.");
      }

      andFilters.push({
        roommateCount: { $gte: parsedRoommateCount },
      });
    }

    if (params.peopleCount !== undefined && params.peopleCount !== "") {
      const parsedPeopleCount = Number(params.peopleCount);
      if (Number.isNaN(parsedPeopleCount) || parsedPeopleCount < 1) {
        throw new Error("peopleCount invalide.");
      }
      andFilters.push({
        rooms: { $gte: parsedPeopleCount },
      });
    }

    if (maxDistance !== undefined && maxDistance !== "") {
      const parsedMaxDistance = Number(maxDistance);

      if (Number.isNaN(parsedMaxDistance) || parsedMaxDistance < 0) {
        throw new Error("maxDistance invalide.");
      }

      andFilters.push({
        campusDistanceKm: { $lte: parsedMaxDistance },
      });
    }

    if (
      preferredGender !== undefined &&
      preferredGender !== "" &&
      preferredGender !== "any"
    ) {
      if (!["male", "female"].includes(String(preferredGender))) {
        throw new Error("preferredGender invalide.");
      }

      andFilters.push({
        preferredGender,
      });
    }

    if (smokingAllowed === "true" || smokingAllowed === "false") {
      andFilters.push({
        smokingAllowed: smokingAllowed === "true",
      });
    }

    if (availableNow === "true") {
      const today = new Date().toISOString().split("T")[0];

      andFilters.push({
        availableFrom: { $lte: today },
      });

      andFilters.push({
        $or: [
          { availableTo: { $gte: today } },
          { availableTo: { $null: true } },
        ],
      });
    }

    const normalizedStartDate = normalizeFilterDate(startDate, "startDate");
    const normalizedEndDate = normalizeFilterDate(endDate, "endDate");

    if (
      normalizedStartDate !== null &&
      normalizedEndDate !== null &&
      normalizedStartDate > normalizedEndDate
    ) {
      throw new Error("startDate ne doit pas dépasser endDate.");
    }

    if (normalizedStartDate !== null) {
      andFilters.push({
        $or: [
          { availableFrom: { $lte: normalizedStartDate } },
          { availableFrom: { $null: true } },
        ],
      });
    }

    if (normalizedEndDate !== null) {
      andFilters.push({
        $or: [
          { availableTo: { $gte: normalizedEndDate } },
          { availableTo: { $null: true } },
        ],
      });
    }

    if (owner !== undefined && owner !== "") {
      const parsedOwner = Number(owner);

      if (Number.isNaN(parsedOwner) || parsedOwner <= 0) {
        throw new Error("owner invalide.");
      }

      andFilters.push({
        owner: parsedOwner,
      });
    }

    if (
      minLat !== undefined ||
      maxLat !== undefined ||
      minLng !== undefined ||
      maxLng !== undefined
    ) {
      if (
        minLat === undefined ||
        maxLat === undefined ||
        minLng === undefined ||
        maxLng === undefined
      ) {
        throw new Error(
          "Pour la recherche par zone, il faut fournir minLat, maxLat, minLng et maxLng."
        );
      }

      const parsedMinLat = Number(minLat);
      const parsedMaxLat = Number(maxLat);
      const parsedMinLng = Number(minLng);
      const parsedMaxLng = Number(maxLng);

      if (
        Number.isNaN(parsedMinLat) ||
        Number.isNaN(parsedMaxLat) ||
        Number.isNaN(parsedMinLng) ||
        Number.isNaN(parsedMaxLng)
      ) {
        throw new Error("Les coordonnées de zone sont invalides.");
      }

      andFilters.push({
        latitude: {
          $gte: parsedMinLat,
          $lte: parsedMaxLat,
        },
      });

      andFilters.push({
        longitude: {
          $gte: parsedMinLng,
          $lte: parsedMaxLng,
        },
      });
    }

    if (andFilters.length > 0) {
      where.$and = andFilters;
    }

    if (normalizedStartDate !== null || normalizedEndDate !== null) {
      const reservationWhere = {
        status: "accepted",
      };

      if (normalizedStartDate !== null && normalizedEndDate !== null) {
        reservationWhere.startDate = { $lte: normalizedEndDate };
        reservationWhere.endDate = { $gte: normalizedStartDate };
      } else if (normalizedStartDate !== null) {
        reservationWhere.endDate = { $gte: normalizedStartDate };
      } else if (normalizedEndDate !== null) {
        reservationWhere.startDate = { $lte: normalizedEndDate };
      }

      const conflictingReservations = await strapi.db
        .query("api::reservation.reservation")
        .findMany({
          where: reservationWhere,
          populate: ["logement"],
        });

      const conflictingLogementIds = conflictingReservations
        .map((reservation) => Number(reservation?.logement?.id || reservation?.logement))
        .filter((id) => !Number.isNaN(id) && id > 0);

      if (conflictingLogementIds.length > 0) {
        andFilters.push({
          id: { $notIn: [...new Set(conflictingLogementIds)] },
        });
      }
    }

    const allowedSortFields = [
      "price",
      "createdAt",
      "rooms",
      "availableFrom",
      "availableTo",
      "title",
      "latitude",
      "longitude",
    ];

    const finalSortBy = allowedSortFields.includes(sortBy)
      ? sortBy
      : "createdAt";
    const finalSortOrder = sortOrder === "asc" ? "asc" : "desc";

    const safePage = Math.max(Number(page) || 1, 1);
    const safePageSize = Math.min(Math.max(Number(pageSize) || 10, 1), 100);
    const start = (safePage - 1) * safePageSize;

    const radiusSearchActive =
      lat !== undefined || lng !== undefined || radius !== undefined;

    let resultatLogements = [];
    let total = 0;

    if (radiusSearchActive) {
      if (lat === undefined || lng === undefined || radius === undefined) {
        throw new Error(
          "Pour la recherche par rayon, il faut fournir lat, lng et radius."
        );
      }

      const parsedLat = Number(lat);
      const parsedLng = Number(lng);
      const parsedRadius = Number(radius);

      if (
        Number.isNaN(parsedLat) ||
        Number.isNaN(parsedLng) ||
        Number.isNaN(parsedRadius)
      ) {
        throw new Error("Les paramètres lat, lng ou radius sont invalides.");
      }

      if (parsedRadius <= 0) {
        throw new Error("radius doit être supérieur à 0.");
      }

      const logements = await strapi.db.query("api::logement.logement").findMany({
        where,
        populate: LOGEMENT_POPULATE,
        orderBy: {
          [finalSortBy]: finalSortOrder,
        },
      });

      resultatLogements = logements
        .filter((logement) => {
          if (
            logement.latitude === null ||
            logement.latitude === undefined ||
            logement.longitude === null ||
            logement.longitude === undefined
          ) {
            return false;
          }

          const distance = calculateDistance(
            parsedLat,
            parsedLng,
            Number(logement.latitude),
            Number(logement.longitude)
          );

          return distance <= parsedRadius;
        })
        .map((logement) => {
          const distance = calculateDistance(
            parsedLat,
            parsedLng,
            Number(logement.latitude),
            Number(logement.longitude)
          );

          return {
            ...logement,
            distance: Number(distance.toFixed(2)),
          };
        })
        .sort((a, b) => a.distance - b.distance);

      total = resultatLogements.length;
    } else {
      total = await strapi.db
        .query("api::logement.logement")
        .count({ where });

      resultatLogements = await strapi.db.query("api::logement.logement").findMany({
        where,
        populate: LOGEMENT_POPULATE,
        orderBy: {
          [finalSortBy]: finalSortOrder,
        },
        start,
        limit: safePageSize,
      });
    }

    const paginatedLogements = radiusSearchActive
      ? resultatLogements.slice(start, start + safePageSize)
      : resultatLogements;

    const amenitiesList = String(amenities || "")
      .split(",")
      .map((item) => normalizeOptionToken(item))
      .filter(Boolean);
    const houseRulesList = String(houseRules || "")
      .split(",")
      .map((item) => normalizeOptionToken(item))
      .filter(Boolean);

    const paginatedWithCoordinates = await Promise.all(
      paginatedLogements.map((logement) => enrichLogementCoordinatesIfMissing(logement))
    );

    const filteredByAmenitiesAndRules = paginatedWithCoordinates.filter((logement) => {
      const logementAmenities = Array.isArray(logement.amenities)
        ? logement.amenities.map((item) => normalizeOptionToken(item))
        : [];
      const logementRules = Array.isArray(logement.houseRules)
        ? logement.houseRules.map((item) => normalizeOptionToken(item))
        : [];

      const amenitiesOk = amenitiesList.every((item) => logementAmenities.includes(item));
      const rulesOk = houseRulesList.every((item) => logementRules.includes(item));
      return amenitiesOk && rulesOk;
    });

    const smartFlags = {
      location,
      maxPrice,
      details,
      wifi: String(wifi || "").toLowerCase() === "true",
      furnished: String(furnished || "").toLowerCase() === "true",
      nearUniversity: String(nearUniversity || "").toLowerCase() === "true",
      transport: String(transport || "").toLowerCase() === "true",
      calme: String(calme || "").toLowerCase() === "true",
    };

    let enriched = filteredByAmenitiesAndRules.map((logement) => ({
      ...logement,
      ...buildSmartRelevance(logement, smartFlags),
    }));

    const normalizedSort = normalizeText(String(sortBy || ""));
    if (normalizedSort === "price_asc" || normalizedSort === "moins_cher") {
      enriched = enriched.sort((a, b) => Number(a.price || 0) - Number(b.price || 0));
    } else if (normalizedSort === "rating_desc" || normalizedSort === "meilleur_rating") {
      enriched = enriched.sort(
        (a, b) => Number(b.averageRating || 0) - Number(a.averageRating || 0)
      );
    } else if (normalizedSort === "newest" || normalizedSort === "nouveau") {
      enriched = enriched.sort(
        (a, b) => new Date(b.createdAt || 0).getTime() - new Date(a.createdAt || 0).getTime()
      );
    } else {
      enriched = enriched.sort(
        (a, b) => Number(b.relevanceScore || 0) - Number(a.relevanceScore || 0)
      );
    }

    return {
      data: enriched,
      meta: {
        pagination: {
          page: safePage,
          pageSize: safePageSize,
          pageCount: Math.ceil(
            ((amenitiesList.length || houseRulesList.length) ? enriched.length : total) /
              safePageSize
          ),
          total: (amenitiesList.length || houseRulesList.length) ? enriched.length : total,
        },
      },
    };
  },

  async findOne(id) {
    const logement = await strapi.db.query("api::logement.logement").findOne({
      where: {
        id: Number(id),
        moderationStatus: { $in: APPROVED_LOGEMENT_STATUSES },
        publicationPaymentStatus: {
          $in: VISIBLE_PUBLICATION_PAYMENT_STATUSES,
        },
      },
      populate: LOGEMENT_POPULATE,
    });

    if (!logement) {
      throw new Error("Logement introuvable");
    }

    return logement;
  },

  async create(userId, data, files = null) {
    const owner = await getOwnerByUser(userId);
    const imagesBase64 = Array.isArray(data?.imagesBase64) ? data.imagesBase64 : [];
    if (data && Object.prototype.hasOwnProperty.call(data, "imagesBase64")) {
      delete data.imagesBase64;
    }

    await enrichLocationCoordinates(data);
    enrichZoneFromLocation(data);

    const publication = await strapi.entityService.create(
      PUBLICATION_ENTITY,
      {
        data: {
          ...data,
          owner: owner.id,
          status: "pending",
          adminComment: null,
        },
      }
    );

    await uploadImagesForPublication(publication.id, files);
    await uploadPublicationImagesFromBase64(publication.id, imagesBase64);

    return await strapi.db.query(PUBLICATION_ENTITY).findOne({
      where: { id: publication.id },
      populate: ["owner", "images"],
    });
  },

  async update(userId, logementId, data, files = null) {
    return await this.requestUpdate(userId, logementId, data, files);
  },

  async requestUpdate(userId, logementId, payload = {}, files = null) {
    const { owner, logement } = await getLogementOwnedByUser(userId, logementId);
    const normalizedZone =
      String(logement?.zone || owner?.owner_zone || "")
        .trim()
        .toLowerCase() || null;
    if (!normalizedZone) {
      throw new Error("Zone du logement introuvable");
    }

    const pendingRequest = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findOne({
      where: {
        logement: Number(logementId),
        status: "pending",
        type: { $in: ["delete", "update"] },
      },
      select: ["id", "type", "status"],
    });
    if (pendingRequest) {
      throw new Error("Une demande est deja en attente pour ce logement");
    }

    const imagesBase64 = normalizeImagesBase64Payload(payload);
    if (Object.prototype.hasOwnProperty.call(payload, "imagesBase64")) {
      delete payload.imagesBase64;
    }

    const changes = normalizeUpdatePayload(payload);
    const hasImage =
      normalizeFiles(getImageInputFromFiles(files)).length > 0 || imagesBase64.length > 0;
    if (!Object.keys(changes).length && !hasImage) {
      throw new Error("Aucune modification detectee");
    }

    const createdRequest = await strapi.entityService.create(LOGEMENT_UPDATE_ENTITY, {
      data: {
        logement: Number(logementId),
        owner: Number(owner.id),
        zone: normalizedZone,
        type: "update",
        changes,
        status: "pending",
      },
      populate: ["logement", "owner"],
    });

    let nextChanges = { ...changes };
    const uploadedImages = await uploadImagesForUpdateRequest({
      requestId: createdRequest.id,
      files,
      imagesBase64,
    });
    if (uploadedImages.length) {
      nextChanges = {
        ...nextChanges,
        imageUrl: String(uploadedImages[0].url),
        imageUrls: uploadedImages.map((item) => String(item.url)),
        newImageIds: uploadedImages
          .map((item) => Number(item.id))
          .filter((id) => id > 0),
      };
      await strapi.entityService.update(LOGEMENT_UPDATE_ENTITY, Number(createdRequest.id), {
        data: {
          changes: nextChanges,
        },
      });
    }

    await notifyUpdateReviewers({
      logement,
      request: {
        ...createdRequest,
        changes: nextChanges,
      },
    });

    return {
      id: createdRequest.id,
      mode: "review_required",
      status: "pending",
      logementId: Number(logementId),
      changes: nextChanges,
    };
  },

  async addImages(userId, logementId, files = null) {
    await getLogementOwnedByUser(userId, logementId);

    const imageInput = getImageInputFromFiles(files);
    const imageFiles = normalizeFiles(imageInput);

    if (!imageFiles.length) {
      throw new Error("Aucune image envoyée");
    }

    await strapi.plugin("upload").service("upload").upload({
      data: {
        refId: Number(logementId),
        ref: "api::logement.logement",
        field: "images",
      },
      files: imageFiles,
    });

    return await strapi.db.query("api::logement.logement").findOne({
      where: { id: Number(logementId) },
      populate: LOGEMENT_POPULATE,
    });
  },

  async delete(userId, logementId) {
    return await this.requestDelete(userId, logementId, {
      reason: "other",
      customReason: "Suppression demandee par le proprietaire",
    });
  },

  async requestDelete(userId, logementId, payload = {}) {
    const { owner, logement } = await getLogementOwnedByUser(userId, logementId);
    const normalizedZone =
      String(logement?.zone || owner?.owner_zone || "")
        .trim()
        .toLowerCase() || null;

    if (!normalizedZone) {
      throw new Error("Zone du logement introuvable");
    }

    const { reason, customReason } = normalizeDeleteReasonPayload(payload);

    const pendingRequest = await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findOne({
      where: {
        logement: Number(logementId),
        status: "pending",
        type: { $in: ["delete", "update"] },
      },
      select: ["id", "status", "type"],
    });

    if (pendingRequest) {
      throw new Error("Une demande est deja en attente pour ce logement");
    }

    const activeReservationExists = await hasActiveReservations(logementId);

    if (!activeReservationExists) {
      const approvedRequest = await strapi.entityService.create(LOGEMENT_UPDATE_ENTITY, {
        data: {
          logement: Number(logementId),
          owner: Number(owner.id),
          zone: normalizedZone,
          type: "delete",
          reason,
          customReason,
          status: "approved",
          adminComment: "Suppression directe: aucune reservation active",
          processedAt: new Date(),
        },
      });

      await strapi.entityService.delete("api::logement.logement", Number(logementId));

      return {
        id: approvedRequest.id,
        mode: "direct_deleted",
        status: "approved",
        logementId: Number(logementId),
        reason,
        customReason,
      };
    }

    const deleteRequest = await strapi.entityService.create(LOGEMENT_UPDATE_ENTITY, {
      data: {
        logement: Number(logementId),
        owner: Number(owner.id),
        zone: normalizedZone,
        type: "delete",
        reason,
        customReason,
        status: "pending",
      },
      populate: ["logement", "owner"],
    });

    await notifyDeleteReviewers({
      logement,
      request: deleteRequest,
    });

    return {
      id: deleteRequest.id,
      mode: "review_required",
      status: "pending",
      logementId: Number(logementId),
      reason,
      customReason,
    };
  },

  async getMyLogements(userId) {
    const owner = await getOwnerByUser(userId);

    const logements = await strapi.db.query("api::logement.logement").findMany({
      where: { owner: owner.id },
      populate: LOGEMENT_POPULATE,
      orderBy: { createdAt: "desc" },
    });

    const logementIds = logements.map((item) => Number(item.id)).filter((id) => id > 0);
    const pendingRequests = logementIds.length
      ? await strapi.db.query(LOGEMENT_UPDATE_ENTITY).findMany({
          where: {
            logement: { $in: logementIds },
            status: "pending",
            type: { $in: ["delete", "update"] },
          },
          select: ["id", "type", "status", "createdAt"],
          populate: {
            logement: {
              select: ["id"],
            },
          },
          limit: 500,
        })
      : [];

    const pendingByLogement = new Map();
    for (const request of pendingRequests) {
      const id = Number(request?.logement?.id || request?.logement || 0);
      if (!id) continue;
      pendingByLogement.set(id, {
        requestId: Number(request.id),
        type: String(request.type || ""),
        status: String(request.status || "pending"),
        createdAt: request.createdAt || null,
      });
    }

    return logements.map((item) => {
      const pending = pendingByLogement.get(Number(item.id));
      return {
        ...item,
        hasPendingUpdate: pending?.type === "update" && pending?.status === "pending",
        hasPendingDelete: pending?.type === "delete" && pending?.status === "pending",
        ownerUpdateStatus: pending?.status ?? null,
        ownerUpdateType: pending?.type ?? null,
      };
    });
  },

  async deleteImage(userId, logementId, imageId) {
    const { logement } = await getLogementOwnedByUser(userId, logementId);

    const targetImage = (logement.images || []).find(
      (img) => Number(img.id) === Number(imageId)
    );

    if (!targetImage) {
      throw new Error("Image introuvable pour ce logement");
    }

    const remainingImages = (logement.images || [])
      .filter((img) => Number(img.id) !== Number(imageId))
      .map((img) => img.id);

    await strapi.entityService.update(
      "api::logement.logement",
      Number(logementId),
      {
        data: {
          images: remainingImages,
        },
      }
    );

    await strapi.plugin("upload").service("upload").remove(targetImage);

    return await strapi.db.query("api::logement.logement").findOne({
      where: { id: Number(logementId) },
      populate: LOGEMENT_POPULATE,
    });
  },

  async replaceImage(userId, logementId, imageId, files = null) {
    await this.deleteImage(userId, logementId, imageId);

    const imageInput = getImageInputFromFiles(files);
    const imageFiles = normalizeFiles(imageInput);

    if (!imageFiles.length) {
      throw new Error("Aucune image envoyée");
    }

    await strapi.plugin("upload").service("upload").upload({
      data: {
        refId: Number(logementId),
        ref: "api::logement.logement",
        field: "images",
      },
      files: [imageFiles[0]],
    });

    return await strapi.db.query("api::logement.logement").findOne({
      where: { id: Number(logementId) },
      populate: LOGEMENT_POPULATE,
    });
  },
};
