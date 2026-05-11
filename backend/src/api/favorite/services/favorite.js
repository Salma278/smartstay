"use strict";

const FAVORITE_POPULATE = {
  user: true,
  logement: {
    populate: ["images", "owner"],
  },
};

const findUserById = async (userId) => {
  if (!userId) {
    throw new Error("Utilisateur non authentifié");
  }

  const user = await strapi.db.query("plugin::users-permissions.user").findOne({
    where: { id: Number(userId) },
    populate: ["role"],
  });

  if (!user) {
    throw new Error("Utilisateur introuvable");
  }

  if (user.blocked) {
    throw new Error("Compte bloqué");
  }

  return user;
};

const findLogementById = async (logementId) => {
  if (!logementId) {
    throw new Error("Logement requis");
  }

  const logement = await strapi.db.query("api::logement.logement").findOne({
    where: {
      id: Number(logementId),
      moderationStatus: "approved",
      publicationPaymentStatus: "paid",
    },
    populate: ["images", "owner"],
  });

  if (!logement) {
    throw new Error("Logement introuvable");
  }

  return logement;
};

const buildFavoriteQuery = (userId, query = {}) => {
  const where = {};

  if (userId) {
    where.user = Number(userId);
  }

  if (query.logementId) {
    where.logement = Number(query.logementId);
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

const getPagination = (query = {}) => {
  const page = Math.max(Number(query.page) || 1, 1);
  const pageSize = Math.min(Math.max(Number(query.pageSize) || 10, 1), 100);
  const start = (page - 1) * pageSize;
  return { page, pageSize, start };
};

const getSort = (query = {}) => {
  const sortBy = ["createdAt", "id"].includes(query.sortBy)
    ? query.sortBy
    : "createdAt";
  const sortOrder = query.sortOrder === "asc" ? "asc" : "desc";
  return { [sortBy]: sortOrder };
};

const findExistingFavorite = async (userId, logementId) => {
  return await strapi.db.query("api::favorite.favorite").findOne({
    where: {
      user: Number(userId),
      logement: Number(logementId),
    },
    populate: FAVORITE_POPULATE,
  });
};

const createFavoriteForUser = async (userId, logementId) => {
  await findUserById(userId);
  await findLogementById(logementId);

  const existingFavorite = await findExistingFavorite(userId, logementId);

  if (existingFavorite) {
    return existingFavorite;
  }

  return await strapi.entityService.create("api::favorite.favorite", {
    data: {
      user: Number(userId),
      logement: Number(logementId),
    },
    populate: FAVORITE_POPULATE,
  });
};

const findFavoriteByIdForUser = async (userId, favoriteId) => {
  const favorite = await strapi.db.query("api::favorite.favorite").findOne({
    where: {
      id: Number(favoriteId),
      user: Number(userId),
    },
    populate: FAVORITE_POPULATE,
  });

  if (!favorite) {
    throw new Error("Favori introuvable");
  }

  return favorite;
};

module.exports = {
  async createFavorite(userId, data) {
    const logementId = Number(data.logementId || data.logement);
    if (!logementId) {
      throw new Error("logementId requis");
    }

    return await createFavoriteForUser(userId, logementId);
  },

  async getFavorites(userId, query = {}) {
    await findUserById(userId);

    const where = buildFavoriteQuery(userId, query);
    const { page, pageSize, start } = getPagination(query);
    const orderBy = getSort(query);

    const data = await strapi.db.query("api::favorite.favorite").findMany({
      where,
      populate: FAVORITE_POPULATE,
      orderBy,
      start,
      limit: pageSize,
    });

    const total = await strapi.db.query("api::favorite.favorite").count({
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

  async getFavoriteById(userId, favoriteId) {
    await findUserById(userId);
    return await findFavoriteByIdForUser(userId, favoriteId);
  },

  async deleteFavoriteById(userId, favoriteId) {
    await findUserById(userId);

    const favorite = await findFavoriteByIdForUser(userId, favoriteId);

    return await strapi.entityService.delete("api::favorite.favorite", favorite.id, {
      populate: FAVORITE_POPULATE,
    });
  },

  async deleteByLogement(userId, logementId) {
    await findUserById(userId);

    const favorite = await findExistingFavorite(userId, logementId);
    if (!favorite) {
      throw new Error("Favori introuvable");
    }

    return await strapi.entityService.delete("api::favorite.favorite", favorite.id, {
      populate: FAVORITE_POPULATE,
    });
  },

  async checkFavorite(userId, logementId) {
    await findUserById(userId);
    if (!logementId) {
      throw new Error("logementId requis");
    }

    const favorite = await findExistingFavorite(userId, logementId);
    return {
      isFavorite: !!favorite,
      favorite: favorite || null,
    };
  },

  async countFavorites(userId, query = {}) {
    await findUserById(userId);

    const where = buildFavoriteQuery(userId, query);
    const total = await strapi.db.query("api::favorite.favorite").count({
      where,
    });

    return {
      count: total,
    };
  },

  async clearFavorites(userId) {
    await findUserById(userId);

    await strapi.db.query("api::favorite.favorite").deleteMany({
      where: {
        user: Number(userId),
      },
    });

    return {
      userId: Number(userId),
      cleared: true,
    };
  },

  async isFavorite(userId, logementId) {
    await findUserById(userId);

    const favorite = await findExistingFavorite(userId, logementId);

    return {
      isFavorite: !!favorite,
      favorite: favorite || null,
    };
  },

  async findAll(query = {}) {
    const where = buildFavoriteQuery(null, query);
    const { page, pageSize, start } = getPagination(query);
    const orderBy = getSort(query);

    const data = await strapi.db.query("api::favorite.favorite").findMany({
      where,
      populate: FAVORITE_POPULATE,
      orderBy,
      start,
      limit: pageSize,
    });

    const total = await strapi.db.query("api::favorite.favorite").count({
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
};
