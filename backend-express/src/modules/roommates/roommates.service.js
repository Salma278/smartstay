"use strict";

const { query } = require("../../config/db");
const { AppError } = require("../../utils/appError");
const { scoreRoommate } = require("../../utils/scoring");

async function getStudentProfileId(userId) {
  const rows = await query("SELECT id, budget_max FROM student_profiles WHERE user_id = :userId LIMIT 1", {
    userId,
  });
  if (rows.length === 0) throw new AppError("Profil étudiant introuvable", 404);
  return rows[0];
}

async function upsertRoommateProfile(userId, payload) {
  const student = await getStudentProfileId(userId);

  await query(
    `INSERT INTO roommate_profiles (
      student_profile_id, budget_max, preferred_city, gender_preference,
      smoking, cleanliness_level, schedule_type, bio
    ) VALUES (
      :studentProfileId, :budgetMax, :preferredCity, :genderPreference,
      :smoking, :cleanlinessLevel, :scheduleType, :bio
    )
    ON DUPLICATE KEY UPDATE
      budget_max = VALUES(budget_max),
      preferred_city = VALUES(preferred_city),
      gender_preference = VALUES(gender_preference),
      smoking = VALUES(smoking),
      cleanliness_level = VALUES(cleanliness_level),
      schedule_type = VALUES(schedule_type),
      bio = VALUES(bio)`,
    {
      studentProfileId: student.id,
      ...payload,
    }
  );

  const profile = await query(
    `SELECT * FROM roommate_profiles WHERE student_profile_id = :studentProfileId LIMIT 1`,
    { studentProfileId: student.id }
  );

  return profile[0];
}

async function searchRoommates(userId, filters) {
  const me = await getStudentProfileId(userId);
  const where = ["sp.user_id <> :userId"];
  const params = {
    userId,
    limit: filters.limit || 20,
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

  const rows = await query(
    `SELECT rp.*, u.full_name, u.email, sp.user_id
     FROM roommate_profiles rp
     JOIN student_profiles sp ON sp.id = rp.student_profile_id
     JOIN users u ON u.id = sp.user_id
     WHERE ${where.join(" AND ")}
     ORDER BY rp.updated_at DESC
     LIMIT :limit OFFSET :offset`,
    params
  );

  return rows.map((candidate) => {
    const criteria = {
      maxBudget: filters.maxBudget,
      smokingPreference: filters.smokingPreference,
      cleanlinessLevel: filters.cleanlinessLevel,
      schedule: filters.schedule,
    };
    const scored = scoreRoommate(candidate, criteria, me);
    return {
      ...candidate,
      compatibilityScore: scored.score,
      compatibilityBreakdown: scored.breakdown,
      explanation:
        scored.score >= 80
          ? "Très bon match de colocation selon le budget et le style de vie."
          : "Match partiel, vérifie les préférences de mode de vie.",
    };
  });
}

async function saveRoommateMatches(userId, candidates) {
  const me = await getStudentProfileId(userId);
  const top = candidates.slice(0, 10);

  for (const c of top) {
    await query(
      `INSERT INTO roommate_matches (
        student_profile_id, matched_student_profile_id, compatibility_score, rationale
      ) VALUES (
        :studentProfileId, :matchedStudentProfileId, :compatibilityScore, :rationale
      )
      ON DUPLICATE KEY UPDATE
        compatibility_score = VALUES(compatibility_score),
        rationale = VALUES(rationale)`,
      {
        studentProfileId: me.id,
        matchedStudentProfileId: c.student_profile_id,
        compatibilityScore: c.compatibilityScore,
        rationale: JSON.stringify(c.compatibilityBreakdown),
      }
    );
  }
}

module.exports = {
  upsertRoommateProfile,
  searchRoommates,
  saveRoommateMatches,
};
