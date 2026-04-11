"use strict";

const axios = require("axios");

const LOGEMENT_POPULATE = ["owner", "images", "favorites", "reviews"];

const calculateDistance = (lat1, lon1, lat2, lon2) => {
  const toRad = (value) => (value * Math.PI) / 180;
  const R = 6371;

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
    const coords = await getCoordinatesFromAddress(data.location);
    data.latitude = coords.latitude;
    data.longitude = coords.longitude;
  }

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

module.exports = {
  async find(params = {}) {
    const {
      location,
      details,
      minPrice,
      maxPrice,
      rooms,
      availableNow,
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
    } = params;

    const where = {};

    if (location) {
      where.location = { $containsi: location };
    }

    if (details) {
      where.details = { $containsi: details };
    }

    if (minPrice !== undefined || maxPrice !== undefined) {
      where.price = {};

      if (minPrice !== undefined && minPrice !== "") {
        const parsedMinPrice = Number(minPrice);
        if (Number.isNaN(parsedMinPrice)) {
          throw new Error("minPrice invalide.");
        }
        where.price.$gte = parsedMinPrice;
      }

      if (maxPrice !== undefined && maxPrice !== "") {
        const parsedMaxPrice = Number(maxPrice);
        if (Number.isNaN(parsedMaxPrice)) {
          throw new Error("maxPrice invalide.");
        }
        where.price.$lte = parsedMaxPrice;
      }
    }

    if (rooms !== undefined && rooms !== "") {
      const parsedRooms = Number(rooms);

      if (Number.isNaN(parsedRooms)) {
        throw new Error("rooms invalide.");
      }

      where.rooms = { $gte: parsedRooms };
    }

    if (availableNow === "true") {
      const today = new Date().toISOString().split("T")[0];
      where.availableFrom = { $lte: today };
      where.availableTo = { $gte: today };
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

      where.latitude = {
        $gte: parsedMinLat,
        $lte: parsedMaxLat,
      };

      where.longitude = {
        $gte: parsedMinLng,
        $lte: parsedMaxLng,
      };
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

    const logements = await strapi.db.query("api::logement.logement").findMany({
      where,
      populate: LOGEMENT_POPULATE,
      orderBy: {
        [finalSortBy]: finalSortOrder,
      },
    });

    let filteredLogements = logements;

    if (lat !== undefined || lng !== undefined || radius !== undefined) {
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

      filteredLogements = logements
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
    }

    const safePage = Math.max(Number(page) || 1, 1);
    const safePageSize = Math.min(Math.max(Number(pageSize) || 10, 1), 100);
    const total = filteredLogements.length;
    const start = (safePage - 1) * safePageSize;
    const paginatedLogements = filteredLogements.slice(
      start,
      start + safePageSize
    );

    return {
      data: paginatedLogements,
      meta: {
        pagination: {
          page: safePage,
          pageSize: safePageSize,
          pageCount: Math.ceil(total / safePageSize),
          total,
        },
      },
    };
  },

  async findOne(id) {
    const logement = await strapi.db.query("api::logement.logement").findOne({
      where: { id: Number(id) },
      populate: LOGEMENT_POPULATE,
    });

    if (!logement) {
      throw new Error("Logement introuvable");
    }

    return logement;
  },

  async create(userId, data, files = null) {
    const owner = await getOwnerByUser(userId);

    await enrichLocationCoordinates(data);

    const logement = await strapi.entityService.create(
      "api::logement.logement",
      {
        data: {
          ...data,
          owner: owner.id,
        },
      }
    );

    await uploadImagesForLogement(logement.id, files);

    return await strapi.db.query("api::logement.logement").findOne({
      where: { id: logement.id },
      populate: LOGEMENT_POPULATE,
    });
  },

  async update(userId, logementId, data, files = null) {
    await getLogementOwnedByUser(userId, logementId);

    await enrichLocationCoordinates(data);

    await strapi.entityService.update(
      "api::logement.logement",
      Number(logementId),
      {
        data,
      }
    );

    await uploadImagesForLogement(Number(logementId), files);

    return await strapi.db.query("api::logement.logement").findOne({
      where: { id: Number(logementId) },
      populate: LOGEMENT_POPULATE,
    });
  },

  async delete(userId, logementId) {
    await getLogementOwnedByUser(userId, logementId);

    return await strapi.entityService.delete(
      "api::logement.logement",
      Number(logementId)
    );
  },

  async getMyLogements(userId) {
    const owner = await getOwnerByUser(userId);

    return await strapi.db.query("api::logement.logement").findMany({
      where: { owner: owner.id },
      populate: LOGEMENT_POPULATE,
      orderBy: { createdAt: "desc" },
    });
  },

  async deleteImage(userId, logementId, imageId) {
    const { logement } = await getLogementOwnedByUser(userId, logementId);

    const imageExists = (logement.images || []).some(
      (img) => Number(img.id) === Number(imageId)
    );

    if (!imageExists) {
      throw new Error("Image introuvable pour ce logement");
    }

    const remainingImages = (logement.images || [])
      .filter((img) => Number(img.id) !== Number(imageId))
      .map((img) => img.id);

    await strapi.entityService.update("api::logement.logement", Number(logementId), {
      data: {
        images: remainingImages,
      },
    });

    await strapi.plugin("upload").service("file").delete({
      id: Number(imageId),
    });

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