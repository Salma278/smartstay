"use strict";

const { query } = require("../../config/db");
const { AppError } = require("../../utils/appError");

async function ensureLandlordId(userId) {
  const rows = await query(
    "SELECT id FROM landlords WHERE user_id = :userId LIMIT 1",
    { userId }
  );
  if (rows.length === 0) throw new AppError("Profil propriétaire requis", 403);
  return rows[0].id;
}

async function addProperty(userId, payload) {
  const landlordId = await ensureLandlordId(userId);
  const result = await query(
    `INSERT INTO properties (
      landlord_id, title, description, city, address, latitude, longitude,
      rent_monthly, currency, housing_type, rooms_count, available_from,
      is_furnished, allows_smoking, allows_pets, near_university_km, suspicious_score
    ) VALUES (
      :landlordId, :title, :description, :city, :address, :latitude, :longitude,
      :rentMonthly, :currency, :housingType, :roomsCount, :availableFrom,
      :isFurnished, :allowsSmoking, :allowsPets, :nearUniversityKm, :suspiciousScore
    )`,
    {
      landlordId,
      ...payload,
    }
  );

  return getPropertyById(result.insertId);
}

async function listProperties(filters = {}) {
  const whereParts = ["p.status = 'active'"];
  const params = {
    limit: filters.limit || 20,
    offset: filters.offset || 0,
  };

  if (filters.city) {
    whereParts.push("p.city = :city");
    params.city = filters.city;
  }
  if (filters.maxBudget) {
    whereParts.push("p.rent_monthly <= :maxBudget");
    params.maxBudget = filters.maxBudget;
  }
  if (filters.housingType) {
    whereParts.push("p.housing_type = :housingType");
    params.housingType = filters.housingType;
  }
  if (filters.availableFrom) {
    whereParts.push("p.available_from <= :availableFrom");
    params.availableFrom = filters.availableFrom;
  }
  if (filters.minScore) {
    whereParts.push("p.quality_score >= :minScore");
    params.minScore = filters.minScore;
  }

  const sql = `
    SELECT p.id, p.title, p.city, p.address, p.rent_monthly, p.currency, p.housing_type,
           p.rooms_count, p.available_from, p.is_furnished, p.allows_smoking, p.allows_pets,
           p.near_university_km, p.suspicious_score, p.quality_score, p.created_at
    FROM properties p
    WHERE ${whereParts.join(" AND ")}
    ORDER BY p.quality_score DESC, p.created_at DESC
    LIMIT :limit OFFSET :offset
  `;

  return query(sql, params);
}

async function getPropertyById(propertyId) {
  const rows = await query(
    `SELECT p.*, l.id AS landlord_id, u.full_name AS landlord_name, u.email AS landlord_email
     FROM properties p
     JOIN landlords l ON l.id = p.landlord_id
     JOIN users u ON u.id = l.user_id
     WHERE p.id = :propertyId
     LIMIT 1`,
    { propertyId }
  );
  if (rows.length === 0) throw new AppError("Logement introuvable", 404);

  const images = await query(
    `SELECT id, image_url, is_cover
     FROM property_images
     WHERE property_id = :propertyId
     ORDER BY is_cover DESC, id ASC`,
    { propertyId }
  );

  const reviews = await query(
    `SELECT id, rating, comment, created_at
     FROM reviews
     WHERE property_id = :propertyId
     ORDER BY created_at DESC
     LIMIT 30`,
    { propertyId }
  );

  return { ...rows[0], images, reviews };
}

async function addFavorite(userId, propertyId) {
  await getPropertyById(propertyId);
  await query(
    `INSERT INTO favorites (user_id, property_id)
     VALUES (:userId, :propertyId)
     ON DUPLICATE KEY UPDATE created_at = CURRENT_TIMESTAMP`,
    { userId, propertyId }
  );
  return { propertyId, favorited: true };
}

module.exports = {
  addProperty,
  listProperties,
  getPropertyById,
  addFavorite,
};
