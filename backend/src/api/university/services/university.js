"use strict";

const UNIVERSITY_ENTITY = "api::university.university";
const ALLOWED_CATEGORIES = new Set(["university", "faculty", "private_faculty"]);

const parseCoordinate = (value, name, min, max) => {
  const parsed = Number(value);
  if (Number.isNaN(parsed)) {
    throw new Error(`${name} invalide`);
  }
  if (parsed < min || parsed > max) {
    throw new Error(`${name} doit être entre ${min} et ${max}`);
  }
  return parsed;
};

const validateCreatePayload = (data = {}) => {
  const name = String(data.name || "").trim();
  const city = String(data.city || "").trim();
  const category = String(data.category || "university").trim().toLowerCase();
  if (!name) throw new Error("name est obligatoire");
  if (!city) throw new Error("city est obligatoire");
  if (!ALLOWED_CATEGORIES.has(category)) {
    throw new Error("category invalide");
  }
  const latitude = parseCoordinate(data.latitude, "latitude", -90, 90);
  const longitude = parseCoordinate(data.longitude, "longitude", -180, 180);
  return { name, city, category, latitude, longitude };
};

module.exports = {
  async findAll(filters = {}) {
    const city = String(filters.city || "").trim();
    const category = String(filters.category || "").trim().toLowerCase();
    const where = {};
    if (city) {
      where.city = { $containsi: city };
    }
    if (ALLOWED_CATEGORIES.has(category)) {
      where.category = category;
    }
    return strapi.db.query(UNIVERSITY_ENTITY).findMany({
      where,
      orderBy: [{ category: "asc" }, { city: "asc" }, { name: "asc" }],
    });
  },

  async findOne(id) {
    const university = await strapi.db.query(UNIVERSITY_ENTITY).findOne({
      where: { id: Number(id) },
    });
    if (!university) throw new Error("Université introuvable");
    return university;
  },

  async create(data = {}) {
    const payload = validateCreatePayload(data);
    return strapi.entityService.create(UNIVERSITY_ENTITY, {
      data: payload,
    });
  },

  async findGrouped(filters = {}) {
    const rows = await this.findAll(filters);
    const grouped = {
      universities: [],
      faculties: [],
      privateFaculties: [],
    };

    for (const item of rows) {
      const category = String(item?.category || "university").toLowerCase();
      if (category === "faculty") {
        grouped.faculties.push(item);
      } else if (category === "private_faculty") {
        grouped.privateFaculties.push(item);
      } else {
        grouped.universities.push(item);
      }
    }

    return grouped;
  },
};
