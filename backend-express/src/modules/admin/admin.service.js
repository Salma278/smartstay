"use strict";

const { query } = require("../../config/db");
const { AppError } = require("../../utils/appError");

function buildPagination(payload) {
  const page = payload.page || 0;
  const pageSize = payload.pageSize || 25;
  return {
    limit: pageSize,
    offset: page * pageSize,
    page,
    pageSize,
  };
}

function containsAny(text, values) {
  const lower = String(text || "").toLowerCase();
  return values.some((v) => lower.includes(v));
}

function detectSuspiciousListing(property, stats = {}, duplicateCount = 0) {
  const reasons = [];
  let points = 0;

  const rent = Number(property.rent_monthly || 0);
  const avg = Number(stats.avg_rent || 0);

  if (rent <= 0) {
    points += 60;
    reasons.push("prix invalide");
  }

  if (avg > 0 && rent > 0) {
    const lowThreshold = avg * 0.45;
    const highThreshold = avg * 2.2;

    if (rent < lowThreshold) {
      points += 35;
      reasons.push("prix anormalement bas pour la zone");
    }
    if (rent > highThreshold) {
      points += 20;
      reasons.push("prix anormalement élevé pour la zone");
    }
  }

  if (!property.address || property.address.length < 8) {
    points += 15;
    reasons.push("adresse incomplète");
  }

  if (!property.description || property.description.length < 40) {
    points += 12;
    reasons.push("description insuffisante");
  }

  if (duplicateCount > 0) {
    points += 40;
    reasons.push("annonce potentiellement dupliquée");
  }

  const level = points >= 70 ? "fraud" : points >= 35 ? "suspicious" : "safe";

  return {
    level,
    score: Math.max(0, Math.min(100, points)),
    reasons,
  };
}

function moderateMessage(message) {
  const text = String(message || "").trim();
  const lower = text.toLowerCase();

  const insults = ["idiot", "stupide", "imbecile", "imbécile", "pute", "salope", "connard", "fdp"];
  const spamMarkers = ["http://", "https://", "bit.ly", "telegram", "whatsapp", "promo", "urgent"];

  const hasInsult = containsAny(lower, insults);
  const hasSpam = containsAny(lower, spamMarkers) || /(.)\1{7,}/.test(lower) || lower.split(" ").length < 3;

  let action = "allow";
  let score = 0;
  const reasons = [];

  if (hasSpam) {
    score += 55;
    reasons.push("contenu assimilé à du spam");
  }

  if (hasInsult) {
    score += 60;
    reasons.push("contenu insultant");
  }

  if (score >= 60) action = "delete";
  else if (score >= 35) action = "flag";

  return {
    action,
    severity: score >= 60 ? "high" : score >= 35 ? "medium" : "low",
    score,
    reasons,
    sanitizedMessage: text.replace(/\s+/g, " "),
  };
}

async function logAdminAction(adminUserId, actionType, targetType, targetId, details, reqMeta = {}) {
  await query(
    `INSERT INTO admin_logs (admin_user_id, action_type, target_type, target_id, details_json, ip_address, user_agent)
     VALUES (:adminUserId, :actionType, :targetType, :targetId, :detailsJson, :ipAddress, :userAgent)`,
    {
      adminUserId,
      actionType,
      targetType,
      targetId: targetId || null,
      detailsJson: JSON.stringify(details || {}),
      ipAddress: reqMeta.ip || null,
      userAgent: reqMeta.userAgent || null,
    }
  );
}

async function listUsers(filters) {
  const { limit, offset, page, pageSize } = buildPagination(filters);
  const where = [];
  const params = { limit, offset };

  if (filters.role) {
    where.push("u.role = :role");
    params.role = filters.role;
  }

  if (filters.status) {
    where.push("u.status = :status");
    params.status = filters.status;
  }

  if (filters.search) {
    where.push("(u.full_name LIKE :search OR u.email LIKE :search)");
    params.search = `%${filters.search}%`;
  }

  const whereSql = where.length ? `WHERE ${where.join(" AND ")}` : "";

  const rows = await query(
    `SELECT u.id, u.full_name, u.email, u.role, u.status, u.trust_score, u.created_at,
            sp.preferred_city, sp.budget_max, l.verification_status
     FROM users u
     LEFT JOIN student_profiles sp ON sp.user_id = u.id
     LEFT JOIN landlords l ON l.user_id = u.id
     ${whereSql}
     ORDER BY u.created_at DESC
     LIMIT :limit OFFSET :offset`,
    params
  );

  const totalRows = await query(
    `SELECT COUNT(*) AS total
     FROM users u
     ${whereSql}`,
    params
  );

  return {
    items: rows,
    pagination: { page, pageSize, total: totalRows[0]?.total || 0 },
  };
}

async function getUserById(userId) {
  const users = await query(
    `SELECT id, full_name, email, phone, role, status, trust_score, created_at
     FROM users
     WHERE id = :userId
     LIMIT 1`,
    { userId }
  );

  if (users.length === 0) {
    throw new AppError("Utilisateur introuvable", 404);
  }

  const history = await query(
    `SELECT endpoint, latency_ms, created_at
     FROM ai_logs
     WHERE user_id = :userId
     ORDER BY created_at DESC
     LIMIT 20`,
    { userId }
  );

  return {
    ...users[0],
    history,
  };
}

async function updateUserStatus(adminUserId, userId, payload, reqMeta) {
  const rows = await query("SELECT id, role FROM users WHERE id = :userId LIMIT 1", { userId });
  if (!rows.length) throw new AppError("Utilisateur introuvable", 404);

  if (rows[0].role === "admin" && payload.status === "banned") {
    throw new AppError("Impossible de bannir un administrateur", 400);
  }

  await query(
    `UPDATE users
     SET status = :status,
         updated_at = CURRENT_TIMESTAMP
     WHERE id = :userId`,
    {
      userId,
      status: payload.status,
    }
  );

  await logAdminAction(adminUserId, "user_status_update", "user", userId, payload, reqMeta);

  return { userId, status: payload.status };
}

async function deleteUser(adminUserId, userId, reqMeta) {
  const rows = await query("SELECT id, role FROM users WHERE id = :userId LIMIT 1", { userId });
  if (!rows.length) throw new AppError("Utilisateur introuvable", 404);
  if (rows[0].role === "admin") throw new AppError("Suppression d'admin interdite", 400);

  await query("DELETE FROM users WHERE id = :userId", { userId });
  await logAdminAction(adminUserId, "user_delete", "user", userId, {}, reqMeta);
  return { userId, deleted: true };
}

async function listProperties(filters) {
  const { limit, offset, page, pageSize } = buildPagination(filters);
  const where = [];
  const params = { limit, offset };

  if (filters.city) {
    where.push("p.city = :city");
    params.city = filters.city;
  }
  if (filters.type) {
    where.push("p.housing_type = :type");
    params.type = filters.type;
  }
  if (filters.status) {
    where.push("p.status = :status");
    params.status = filters.status;
  }
  if (filters.minPrice !== undefined) {
    where.push("p.rent_monthly >= :minPrice");
    params.minPrice = filters.minPrice;
  }
  if (filters.maxPrice !== undefined) {
    where.push("p.rent_monthly <= :maxPrice");
    params.maxPrice = filters.maxPrice;
  }
  if (filters.suspiciousOnly) {
    where.push("(p.suspicious_score >= 35 OR fp.risk_level IN ('suspicious','fraud'))");
  }

  const whereSql = where.length ? `WHERE ${where.join(" AND ")}` : "";

  const items = await query(
    `SELECT p.id, p.title, p.city, p.address, p.rent_monthly, p.housing_type, p.status,
            p.suspicious_score, p.quality_score, p.available_from, p.created_at,
            fp.risk_level, fp.reasons_json
     FROM properties p
     LEFT JOIN flagged_properties fp ON fp.property_id = p.id
     ${whereSql}
     ORDER BY p.created_at DESC
     LIMIT :limit OFFSET :offset`,
    params
  );

  const totalRows = await query(
    `SELECT COUNT(*) AS total
     FROM properties p
     LEFT JOIN flagged_properties fp ON fp.property_id = p.id
     ${whereSql}`,
    params
  );

  return {
    items,
    pagination: { page, pageSize, total: totalRows[0]?.total || 0 },
  };
}

async function validateProperty(adminUserId, propertyId, payload, reqMeta) {
  const properties = await query("SELECT id FROM properties WHERE id = :propertyId LIMIT 1", { propertyId });
  if (!properties.length) throw new AppError("Logement introuvable", 404);

  const nextStatus = payload.approved ? "active" : "paused";
  await query(
    `UPDATE properties
     SET status = :status,
         suspicious_score = CASE WHEN :approved = 1 THEN LEAST(suspicious_score, 30) ELSE GREATEST(suspicious_score, 40) END,
         updated_at = CURRENT_TIMESTAMP
     WHERE id = :propertyId`,
    {
      propertyId,
      status: nextStatus,
      approved: payload.approved ? 1 : 0,
    }
  );

  await logAdminAction(
    adminUserId,
    payload.approved ? "property_validate" : "property_reject",
    "property",
    propertyId,
    payload,
    reqMeta
  );

  return { propertyId, status: nextStatus };
}

async function updateProperty(adminUserId, propertyId, payload, reqMeta) {
  const allowed = [
    "title",
    "description",
    "city",
    "address",
    "rent_monthly",
    "housing_type",
    "available_from",
    "is_furnished",
    "allows_smoking",
    "allows_pets",
    "suspicious_score",
    "quality_score",
  ];

  const keys = Object.keys(payload).filter((k) => allowed.includes(k));
  if (!keys.length) throw new AppError("Aucune donnée valide à modifier", 400);

  const setSql = keys.map((k) => `${k} = :${k}`).join(", ");
  await query(
    `UPDATE properties
     SET ${setSql}, updated_at = CURRENT_TIMESTAMP
     WHERE id = :propertyId`,
    { ...payload, propertyId }
  );

  await logAdminAction(adminUserId, "property_update", "property", propertyId, payload, reqMeta);
  return { propertyId, updated: true };
}

async function deleteProperty(adminUserId, propertyId, reqMeta) {
  await query(
    `UPDATE properties
     SET status = 'deleted', updated_at = CURRENT_TIMESTAMP
     WHERE id = :propertyId`,
    { propertyId }
  );

  await logAdminAction(adminUserId, "property_delete", "property", propertyId, {}, reqMeta);
  return { propertyId, deleted: true };
}

async function analyzePropertyRisk(adminUserId, propertyId, reqMeta) {
  const rows = await query(
    `SELECT p.*
     FROM properties p
     WHERE p.id = :propertyId
     LIMIT 1`,
    { propertyId }
  );
  if (!rows.length) throw new AppError("Logement introuvable", 404);

  const property = rows[0];

  const statsRows = await query(
    `SELECT AVG(rent_monthly) AS avg_rent
     FROM properties
     WHERE city = :city AND housing_type = :housingType AND status <> 'deleted'`,
    { city: property.city, housingType: property.housing_type }
  );

  const duplicateRows = await query(
    `SELECT COUNT(*) AS total
     FROM properties
     WHERE id <> :propertyId
       AND landlord_id = :landlordId
       AND (
         title = :title OR
         address = :address
       )`,
    {
      propertyId,
      landlordId: property.landlord_id,
      title: property.title,
      address: property.address,
    }
  );

  const risk = detectSuspiciousListing(property, statsRows[0] || {}, (duplicateRows[0]?.total || 0) > 0 ? 1 : 0);

  await query(
    `INSERT INTO flagged_properties (property_id, risk_level, score, reasons_json, detected_by, reviewed)
     VALUES (:propertyId, :riskLevel, :score, :reasonsJson, 'ai', 0)
     ON DUPLICATE KEY UPDATE
       risk_level = VALUES(risk_level),
       score = VALUES(score),
       reasons_json = VALUES(reasons_json),
       detected_at = CURRENT_TIMESTAMP,
       reviewed = 0`,
    {
      propertyId,
      riskLevel: risk.level,
      score: risk.score,
      reasonsJson: JSON.stringify(risk.reasons),
    }
  );

  await query(
    `UPDATE properties
     SET suspicious_score = :score,
         updated_at = CURRENT_TIMESTAMP
     WHERE id = :propertyId`,
    {
      propertyId,
      score: risk.score,
    }
  );

  await logAdminAction(adminUserId, "property_ai_risk_scan", "property", propertyId, risk, reqMeta);
  return risk;
}

async function listRoommates(filters) {
  const { limit, offset, page, pageSize } = buildPagination(filters);
  const where = ["1=1"];
  const params = { limit, offset };

  if (filters.city) {
    where.push("rp.preferred_city = :city");
    params.city = filters.city;
  }

  if (filters.search) {
    where.push("(u.full_name LIKE :search OR u.email LIKE :search)");
    params.search = `%${filters.search}%`;
  }

  const whereSql = `WHERE ${where.join(" AND ")}`;

  const items = await query(
    `SELECT rp.id, rp.student_profile_id, rp.preferred_city, rp.budget_max, rp.smoking,
            rp.cleanliness_level, rp.schedule_type, u.id AS user_id, u.full_name, u.email
     FROM roommate_profiles rp
     JOIN student_profiles sp ON sp.id = rp.student_profile_id
     JOIN users u ON u.id = sp.user_id
     ${whereSql}
     ORDER BY rp.updated_at DESC
     LIMIT :limit OFFSET :offset`,
    params
  );

  const totalRows = await query(
    `SELECT COUNT(*) AS total
     FROM roommate_profiles rp
     JOIN student_profiles sp ON sp.id = rp.student_profile_id
     JOIN users u ON u.id = sp.user_id
     ${whereSql}`,
    params
  );

  return {
    items,
    pagination: { page, pageSize, total: totalRows[0]?.total || 0 },
  };
}

async function deleteRoommateProfile(adminUserId, profileId, reqMeta) {
  await query("DELETE FROM roommate_profiles WHERE id = :profileId", { profileId });
  await logAdminAction(adminUserId, "roommate_profile_delete", "roommate_profile", profileId, {}, reqMeta);
  return { profileId, deleted: true };
}

async function listConversations(filters) {
  const { limit, offset, page, pageSize } = buildPagination(filters);

  const items = await query(
    `SELECT c.id, c.property_id, c.created_at, c.updated_at,
            p.title AS property_title,
            COUNT(m.id) AS message_count
     FROM conversations c
     LEFT JOIN properties p ON p.id = c.property_id
     LEFT JOIN messages m ON m.conversation_id = c.id
     GROUP BY c.id, c.property_id, c.created_at, c.updated_at, p.title
     ORDER BY c.updated_at DESC
     LIMIT :limit OFFSET :offset`,
    { limit, offset }
  );

  const totalRows = await query("SELECT COUNT(*) AS total FROM conversations");

  return {
    items,
    pagination: { page, pageSize, total: totalRows[0]?.total || 0 },
  };
}

async function removeMessage(adminUserId, messageId, reqMeta) {
  await query("DELETE FROM messages WHERE id = :messageId", { messageId });
  await logAdminAction(adminUserId, "message_delete", "message", messageId, {}, reqMeta);
  return { messageId, deleted: true };
}

async function moderateMessageContent(message) {
  return moderateMessage(message);
}

async function listAiLogs(filters) {
  const { limit, offset, page, pageSize } = buildPagination(filters);
  const where = [];
  const params = { limit, offset };

  if (filters.endpoint) {
    where.push("endpoint = :endpoint");
    params.endpoint = filters.endpoint;
  }
  if (filters.userId) {
    where.push("user_id = :userId");
    params.userId = filters.userId;
  }

  const whereSql = where.length ? `WHERE ${where.join(" AND ")}` : "";

  const items = await query(
    `SELECT id, user_id, endpoint, model_name, latency_ms, created_at
     FROM ai_logs
     ${whereSql}
     ORDER BY created_at DESC
     LIMIT :limit OFFSET :offset`,
    params
  );

  const totals = await query(
    `SELECT COUNT(*) AS total
     FROM ai_logs
     ${whereSql}`,
    params
  );

  return {
    items,
    pagination: { page, pageSize, total: totals[0]?.total || 0 },
  };
}

async function listAiErrors(filters) {
  const { limit, offset, page, pageSize } = buildPagination(filters);
  const items = await query(
    `SELECT id, user_id, endpoint, model_name, latency_ms, response_payload, created_at
     FROM ai_logs
     WHERE latency_ms >= 10000
        OR JSON_EXTRACT(response_payload, '$.error') IS NOT NULL
     ORDER BY created_at DESC
     LIMIT :limit OFFSET :offset`,
    { limit, offset }
  );

  const totals = await query(
    `SELECT COUNT(*) AS total
     FROM ai_logs
     WHERE latency_ms >= 10000
        OR JSON_EXTRACT(response_payload, '$.error') IS NOT NULL`
  );

  return {
    items,
    pagination: { page, pageSize, total: totals[0]?.total || 0 },
  };
}

async function listReports(filters) {
  const { limit, offset, page, pageSize } = buildPagination(filters);
  const where = [];
  const params = { limit, offset };

  if (filters.status) {
    where.push("r.status = :status");
    params.status = filters.status;
  }

  const whereSql = where.length ? `WHERE ${where.join(" AND ")}` : "";

  const items = await query(
    `SELECT r.id, r.reporter_user_id, r.reported_user_id, r.property_id, r.message_id,
            r.reason, r.status, r.created_at,
            ru.full_name AS reporter_name,
            uu.full_name AS reported_name,
            p.title AS property_title
     FROM reports r
     LEFT JOIN users ru ON ru.id = r.reporter_user_id
     LEFT JOIN users uu ON uu.id = r.reported_user_id
     LEFT JOIN properties p ON p.id = r.property_id
     ${whereSql}
     ORDER BY r.created_at DESC
     LIMIT :limit OFFSET :offset`,
    params
  );

  const totals = await query(
    `SELECT COUNT(*) AS total
     FROM reports r
     ${whereSql}`,
    params
  );

  return {
    items,
    pagination: { page, pageSize, total: totals[0]?.total || 0 },
  };
}

async function resolveReport(adminUserId, reportId, payload, reqMeta) {
  await query(
    `UPDATE reports
     SET status = :status,
         resolution_note = :note,
         resolved_by_admin_id = :adminId,
         resolved_at = CURRENT_TIMESTAMP,
         updated_at = CURRENT_TIMESTAMP
     WHERE id = :reportId`,
    {
      reportId,
      status: payload.status,
      note: payload.note || null,
      adminId: adminUserId,
    }
  );

  await logAdminAction(adminUserId, "report_status_update", "report", reportId, payload, reqMeta);

  return { reportId, status: payload.status };
}

async function dashboardSummary() {
  const [
    userRows,
    listingRows,
    suspiciousRows,
    matchRows,
    aiUsageRows,
  ] = await Promise.all([
    query("SELECT COUNT(*) AS total FROM users"),
    query("SELECT COUNT(*) AS total, SUM(status = 'active') AS active_total FROM properties"),
    query("SELECT COUNT(*) AS total FROM flagged_properties WHERE risk_level IN ('suspicious','fraud')"),
    query("SELECT AVG(compatibility_score) AS avg_score, COUNT(*) AS total FROM roommate_matches"),
    query("SELECT COUNT(*) AS total FROM ai_logs WHERE created_at >= DATE_SUB(NOW(), INTERVAL 7 DAY)"),
  ]);

  return {
    usersCount: userRows[0]?.total || 0,
    listingsCount: listingRows[0]?.total || 0,
    activeListingsCount: Number(listingRows[0]?.active_total || 0),
    suspiciousListingsCount: suspiciousRows[0]?.total || 0,
    roommateMatchingRate: Number(matchRows[0]?.avg_score || 0),
    aiUsage7d: aiUsageRows[0]?.total || 0,
  };
}

module.exports = {
  detectSuspiciousListing,
  moderateMessage,
  listUsers,
  getUserById,
  updateUserStatus,
  deleteUser,
  listProperties,
  validateProperty,
  updateProperty,
  deleteProperty,
  analyzePropertyRisk,
  listRoommates,
  deleteRoommateProfile,
  listConversations,
  removeMessage,
  moderateMessageContent,
  listAiLogs,
  listAiErrors,
  listReports,
  resolveReport,
  dashboardSummary,
};
