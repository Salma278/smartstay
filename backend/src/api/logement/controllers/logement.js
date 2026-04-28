"use strict";

const logementService = require("../services/logement");

const validateCoordinates = (data) => {
  if (!data || typeof data !== "object" || Array.isArray(data)) {
    throw new Error("Les données envoyées sont invalides.");
  }

  if (
    data.latitude !== undefined &&
    data.latitude !== null &&
    data.latitude !== ""
  ) {
    const lat = Number(data.latitude);

    if (Number.isNaN(lat) || lat < -90 || lat > 90) {
      throw new Error("Latitude invalide. Elle doit être entre -90 et 90.");
    }

    data.latitude = lat;
  } else if (data.latitude === "") {
    data.latitude = null;
  }

  if (
    data.longitude !== undefined &&
    data.longitude !== null &&
    data.longitude !== ""
  ) {
    const lng = Number(data.longitude);

    if (Number.isNaN(lng) || lng < -180 || lng > 180) {
      throw new Error("Longitude invalide. Elle doit être entre -180 et 180.");
    }

    data.longitude = lng;
  } else if (data.longitude === "") {
    data.longitude = null;
  }

  const hasLatitude = data.latitude !== undefined && data.latitude !== null;
  const hasLongitude = data.longitude !== undefined && data.longitude !== null;

  if ((hasLatitude && !hasLongitude) || (!hasLatitude && hasLongitude)) {
    throw new Error("Latitude et longitude doivent être fournies ensemble.");
  }
};

const validateLogementData = (data, isUpdate = false) => {
  if (!data || typeof data !== "object" || Array.isArray(data)) {
    throw new Error("Les données du logement sont invalides.");
  }

  if (!isUpdate) {
    if (!data.title || String(data.title).trim() === "") {
      throw new Error("Le titre est obligatoire.");
    }

    if (!data.location || String(data.location).trim() === "") {
      throw new Error("La localisation est obligatoire.");
    }

    if (data.price === undefined || data.price === null || data.price === "") {
      throw new Error("Le prix est obligatoire.");
    }
  }

  if (data.price !== undefined && data.price !== null && data.price !== "") {
    const price = Number(data.price);
    if (Number.isNaN(price) || price < 0) {
      throw new Error("Le prix doit être un nombre positif.");
    }
    data.price = price;
  }

  if (data.rooms !== undefined && data.rooms !== null && data.rooms !== "") {
    const rooms = Number(data.rooms);
    if (Number.isNaN(rooms) || rooms < 0) {
      throw new Error("Le nombre de chambres doit être un nombre positif.");
    }
    data.rooms = rooms;
  }

  if (
    data.roommateCount !== undefined &&
    data.roommateCount !== null &&
    data.roommateCount !== ""
  ) {
    const roommateCount = Number(data.roommateCount);
    if (Number.isNaN(roommateCount) || roommateCount < 0) {
      throw new Error("Le nombre de colocataires doit être un nombre positif.");
    }
    data.roommateCount = roommateCount;
  }

  if (
    data.campusDistanceKm !== undefined &&
    data.campusDistanceKm !== null &&
    data.campusDistanceKm !== ""
  ) {
    const campusDistanceKm = Number(data.campusDistanceKm);
    if (Number.isNaN(campusDistanceKm) || campusDistanceKm < 0) {
      throw new Error("La distance universite doit être un nombre positif.");
    }
    data.campusDistanceKm = campusDistanceKm;
  }

  if (data.amenities !== undefined && !Array.isArray(data.amenities)) {
    throw new Error("Les equipements doivent être envoyés sous forme de liste.");
  }

  if (data.houseRules !== undefined && !Array.isArray(data.houseRules)) {
    throw new Error("Les règles doivent être envoyées sous forme de liste.");
  }
};

const parseRequestData = (ctx) => {
  try {
    const body = ctx.request.body || {};

    if (body.data !== undefined) {
      if (typeof body.data === "string") {
        return JSON.parse(body.data);
      }

      if (typeof body.data === "object" && body.data !== null) {
        return body.data;
      }
    }

    return body;
  } catch (error) {
    throw new Error("Champ data invalide, JSON attendu");
  }
};

const handleControllerError = (ctx, err, fallbackMessage) => {
  strapi.log.error(fallbackMessage, err);

  const message = err.message || fallbackMessage;

  if (message.includes("introuvable")) {
    return ctx.notFound(message);
  }

  if (
    message.includes("Non connecté") ||
    message.includes("token") ||
    message.includes("authentifié")
  ) {
    return ctx.unauthorized(message);
  }

  if (
    message.includes("Vous ne pouvez") ||
    message.includes("Accès refusé") ||
    message.includes("Interdit")
  ) {
    return ctx.forbidden(message);
  }

  return ctx.badRequest(message);
};

module.exports = {
  async find(ctx) {
    try {
      const result = await logementService.find(ctx.query || {});
      ctx.body = result;
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la récupération des logements"
      );
    }
  },

  async findOne(ctx) {
    try {
      const { id } = ctx.params;
      const result = await logementService.findOne(id);
      ctx.body = result;
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la récupération du logement"
      );
    }
  },

  async create(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const data = parseRequestData(ctx);
      validateCoordinates(data);
      validateLogementData(data, false);

      const files = ctx.request.files || null;
      const result = await logementService.create(user.id, data, files);

      ctx.body = {
        message: "Demande de publication envoyee avec succes",
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la création du logement"
      );
    }
  },

  async update(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const data = parseRequestData(ctx);
      validateCoordinates(data);
      validateLogementData(data, true);

      const files = ctx.request.files || null;
      const result = await logementService.requestUpdate(user.id, id, data, files);

      ctx.body = {
        message: "Demande de modification envoyee. En attente de validation admin.",
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la mise à jour du logement"
      );
    }
  },

  async requestUpdate(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const data = parseRequestData(ctx);
      validateCoordinates(data);
      validateLogementData(data, true);

      const files = ctx.request.files || null;
      const result = await logementService.requestUpdate(user.id, id, data, files);

      ctx.body = {
        message: "Demande de modification envoyee. En attente de validation admin.",
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la demande de modification du logement"
      );
    }
  },

  async delete(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const data = parseRequestData(ctx);
      const result = await logementService.requestDelete(user.id, id, data);

      ctx.body = {
        message:
          result?.mode === "direct_deleted"
            ? "Logement supprimé avec succès"
            : "Demande de suppression envoyée avec succès",
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la suppression du logement"
      );
    }
  },

  async requestDelete(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const data = parseRequestData(ctx);
      const result = await logementService.requestDelete(user.id, id, data);

      ctx.body = {
        message:
          result?.mode === "direct_deleted"
            ? "Logement supprimé directement"
            : "Demande de suppression envoyee. En attente de validation admin.",
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la demande de suppression du logement"
      );
    }
  },

  async getMyLogements(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const result = await logementService.getMyLogements(user.id);

      ctx.body = {
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la récupération de vos logements"
      );
    }
  },

  async addImages(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id } = ctx.params;
      const files = ctx.request.files || null;

      const result = await logementService.addImages(user.id, id, files);

      ctx.body = {
        message: "Images ajoutées avec succès",
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de l'ajout des images"
      );
    }
  },

  async deleteImage(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id, imageId } = ctx.params;
      const result = await logementService.deleteImage(user.id, id, imageId);

      ctx.body = {
        message: "Image supprimée avec succès",
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors de la suppression de l'image"
      );
    }
  },

  async replaceImage(ctx) {
    try {
      const user = ctx.state.user;

      if (!user) {
        return ctx.unauthorized("Non connecté");
      }

      const { id, imageId } = ctx.params;
      const files = ctx.request.files || null;
      const result = await logementService.replaceImage(
        user.id,
        id,
        imageId,
        files
      );

      ctx.body = {
        message: "Image remplacée avec succès",
        data: result,
      };
    } catch (err) {
      return handleControllerError(
        ctx,
        err,
        "Erreur lors du remplacement de l'image"
      );
    }
  },  
};
