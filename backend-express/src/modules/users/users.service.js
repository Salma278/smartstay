"use strict";

const { query } = require("../../config/db");
const { AppError } = require("../../utils/appError");

async function getMyProfile(userId) {
  const users = await query(
    `SELECT id, full_name, email, phone, role, created_at
     FROM users
     WHERE id = :userId
     LIMIT 1`,
    { userId }
  );
  if (users.length === 0) {
    throw new AppError("Utilisateur introuvable", 404);
  }

  const user = users[0];
  let studentProfile = null;
  let landlordProfile = null;

  if (user.role === "student") {
    const profiles = await query(
      `SELECT id, budget_max, preferred_city, university_name,
              gender, university_latitude, university_longitude, lifestyle,
              smoking_preference, pets_preference, bio
       FROM student_profiles
       WHERE user_id = :userId
       LIMIT 1`,
      { userId }
    );
    studentProfile = profiles[0] || null;
  }

  if (user.role === "landlord") {
    const profiles = await query(
      `SELECT id, agency_name, verification_status
       FROM landlords
       WHERE user_id = :userId
       LIMIT 1`,
      { userId }
    );
    landlordProfile = profiles[0] || null;
  }

  return {
    user,
    studentProfile,
    landlordProfile,
  };
}

module.exports = {
  getMyProfile,
};
