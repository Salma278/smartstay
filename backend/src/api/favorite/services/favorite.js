"use strict";

const FAVORITE_POPULATE = {
  etudiant: {
    populate: ["user"],
  },
  logement: {
    populate: ["owner", "images", "reviews"],
  },
};

const getEtudiantByUserId = async (userId) => {
  const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { user: Number(userId) },
    populate: ["user"],
  });

  if (!etudiant) {
    throw new Error("Profil étudiant introuvable");
  }

  return etudiant;
};

module.exports = {
  async find() {
    return await strapi.db.query("api::favorite.favorite").findMany({
      populate: FAVORITE_POPULATE,
      orderBy: { createdAt: "desc" },
    });
  },

  async findOne(id) {
    const favorite = await strapi.db.query("api::favorite.favorite").findOne({
      where: { id: Number(id) },
      populate: FAVORITE_POPULATE,
    });

    if (!favorite) {
      throw new Error("Favori introuvable");
    }

    return favorite;
  },

  async create(userId, data) {
    const etudiant = await getEtudiantByUserId(userId);

    const logementId = Number(data.logement);

    if (!logementId) {
      throw new Error("Logement requis");
    }

    const logement = await strapi.db.query("api::logement.logement").findOne({
      where: { id: logementId },
      populate: ["owner", "images"],
    });

    if (!logement) {
      throw new Error("Logement introuvable");
    }

    const existingFavorite = await strapi.db
      .query("api::favorite.favorite")
      .findOne({
        where: {
          etudiant: etudiant.id,
          logement: logementId,
        },
      });

    if (existingFavorite) {
      throw new Error("Ce logement est déjà dans vos favoris");
    }

    return await strapi.entityService.create("api::favorite.favorite", {
      data: {
        etudiant: etudiant.id,
        logement: logementId,
      },
      populate: FAVORITE_POPULATE,
    });
  },

  async delete(userId, favoriteId) {
    const etudiant = await getEtudiantByUserId(userId);

    const favorite = await strapi.db.query("api::favorite.favorite").findOne({
      where: { id: Number(favoriteId) },
      populate: {
        etudiant: true,
        logement: true,
      },
    });

    if (!favorite) {
      throw new Error("Favori introuvable");
    }

    if (!favorite.etudiant || favorite.etudiant.id !== etudiant.id) {
      throw new Error("Vous ne pouvez supprimer que vos favoris");
    }

    return await strapi.entityService.delete(
      "api::favorite.favorite",
      Number(favoriteId)
    );
  },

  async deleteByLogement(userId, logementId) {
    const etudiant = await getEtudiantByUserId(userId);

    const favorite = await strapi.db.query("api::favorite.favorite").findOne({
      where: {
        etudiant: etudiant.id,
        logement: Number(logementId),
      },
      populate: FAVORITE_POPULATE,
    });

    if (!favorite) {
      throw new Error("Favori introuvable pour ce logement");
    }

    return await strapi.entityService.delete(
      "api::favorite.favorite",
      Number(favorite.id)
    );
  },

  async getMyFavorites(userId) {
    const etudiant = await getEtudiantByUserId(userId);

    return await strapi.db.query("api::favorite.favorite").findMany({
      where: { etudiant: etudiant.id },
      populate: FAVORITE_POPULATE,
      orderBy: { createdAt: "desc" },
    });
  },
};