"use strict";

const { query } = require("../../config/db");
const { AppError } = require("../../utils/appError");

async function getStudentContext(userId) {
  const rows = await query(
    `SELECT u.id AS user_id, u.full_name, u.email, sp.id AS student_profile_id,
            sp.budget_max, sp.preferred_city, sp.university_name, sp.gender,
            sp.university_latitude, sp.university_longitude,
            sp.lifestyle, sp.smoking_preference, sp.pets_preference
     FROM users u
     LEFT JOIN student_profiles sp ON sp.user_id = u.id
     WHERE u.id = :userId
     LIMIT 1`,
    { userId }
  );
  if (rows.length === 0) throw new AppError("Utilisateur introuvable", 404);
  return rows[0];
}

async function findProperties(filters = {}) {
  const where = ["p.status = 'active'"];
  const params = {
    limit: filters.limit || 10,
    offset: filters.offset || 0,
  };

  if (filters.city) {
    where.push("p.city = :city");
    params.city = filters.city;
  }
  if (filters.maxBudget) {
    where.push("p.rent_monthly <= :maxBudget");
    params.maxBudget = filters.maxBudget;
  }
  if (filters.housingType) {
    where.push("p.housing_type = :housingType");
    params.housingType = filters.housingType;
  }
  if (filters.availableFrom) {
    where.push("p.available_from <= :availableFrom");
    params.availableFrom = filters.availableFrom;
  }
  if (filters.maxDistanceKm) {
    where.push("(p.near_university_km IS NULL OR p.near_university_km <= :maxDistanceKm)");
    params.maxDistanceKm = filters.maxDistanceKm;
  }

  return query(
    `SELECT p.*, u.full_name AS landlord_name
     FROM properties p
     JOIN landlords l ON l.id = p.landlord_id
     JOIN users u ON u.id = l.user_id
     WHERE ${where.join(" AND ")}
     ORDER BY p.quality_score DESC, p.created_at DESC
     LIMIT :limit OFFSET :offset`,
    params
  );
}

async function findRoommates(currentUserId, filters = {}) {
  const where = ["sp.user_id <> :currentUserId"];
  const params = {
    currentUserId,
    limit: filters.limit || 10,
    offset: filters.offset || 0,
  };

  if (filters.city) {
    where.push("rp.preferred_city = :city");
    params.city = filters.city;
  }
  if (filters.maxBudget) {
    where.push("rp.budget_max <= :maxBudget");
    params.maxBudget = filters.maxBudget;
  }
  if (filters.smokingPreference !== null && filters.smokingPreference !== undefined) {
    where.push("rp.smoking = :smokingPreference");
    params.smokingPreference = Boolean(filters.smokingPreference);
  }
  if (filters.cleanlinessLevel) {
    where.push("rp.cleanliness_level = :cleanlinessLevel");
    params.cleanlinessLevel = filters.cleanlinessLevel;
  }
  if (filters.preferredGender) {
    where.push("sp.gender = :preferredGender");
    params.preferredGender = filters.preferredGender;
  }
  if (filters.schedule) {
    where.push("rp.schedule_type = :schedule");
    params.schedule = filters.schedule;
  }

  return query(
    `SELECT rp.*, sp.user_id, sp.gender, u.full_name, u.email
     FROM roommate_profiles rp
     JOIN student_profiles sp ON sp.id = rp.student_profile_id
     JOIN users u ON u.id = sp.user_id
     WHERE ${where.join(" AND ")}
     ORDER BY rp.updated_at DESC
     LIMIT :limit OFFSET :offset`,
    params
  );
}

async function getPropertyById(propertyId) {
  const rows = await query("SELECT * FROM properties WHERE id = :propertyId LIMIT 1", { propertyId });
  if (rows.length === 0) throw new AppError("Logement introuvable", 404);
  return rows[0];
}

async function saveAiLog(data) {
  await query(
    `INSERT INTO ai_logs (user_id, endpoint, request_payload, response_payload, model_name, latency_ms)
     VALUES (:userId, :endpoint, :requestPayload, :responsePayload, :modelName, :latencyMs)`,
    {
      userId: data.userId,
      endpoint: data.endpoint,
      requestPayload: JSON.stringify(data.requestPayload || {}),
      responsePayload: JSON.stringify(data.responsePayload || {}),
      modelName: data.modelName || null,
      latencyMs: data.latencyMs || null,
    }
  );
}

async function saveSearchHistory(data) {
  await query(
    `INSERT INTO search_history (user_id, query_text, filters_json, result_count)
     VALUES (:userId, :queryText, :filtersJson, :resultCount)`,
    {
      userId: data.userId,
      queryText: data.queryText || null,
      filtersJson: JSON.stringify(data.filters || {}),
      resultCount: data.resultCount || 0,
    }
  );
}

async function getRecommendationHistory(userId, limit = 20) {
  return query(
    `SELECT id, endpoint, model_name, latency_ms, response_payload, created_at
     FROM ai_logs
     WHERE user_id = :userId
       AND endpoint IN (
         '/api/ai/recommend-housing',
         '/api/ai/recommend-roommates',
         '/api/ai/compare-properties',
         '/api/ai/analyze-listing'
       )
     ORDER BY created_at DESC
     LIMIT :limit`,
    { userId, limit }
  );
}

module.exports = {
  getStudentContext,
  findProperties,
  findRoommates,
  getPropertyById,
  saveAiLog,
  saveSearchHistory,
  getRecommendationHistory,
};
