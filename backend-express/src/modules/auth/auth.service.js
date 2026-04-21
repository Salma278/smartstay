"use strict";

const bcrypt = require("bcryptjs");
const { query } = require("../../config/db");
const { AppError } = require("../../utils/appError");
const { signToken } = require("../../utils/jwt");

async function register(payload) {
  const existing = await query("SELECT id FROM users WHERE email = :email LIMIT 1", {
    email: payload.email.toLowerCase(),
  });

  if (existing.length > 0) {
    throw new AppError("Email déjà utilisé", 409);
  }

  const passwordHash = await bcrypt.hash(payload.password, 10);
  const result = await query(
    `INSERT INTO users (full_name, email, password_hash, phone, role)
     VALUES (:fullName, :email, :passwordHash, :phone, :role)`,
    {
      fullName: payload.fullName,
      email: payload.email.toLowerCase(),
      passwordHash,
      phone: payload.phone || null,
      role: payload.role,
    }
  );

  if (payload.role === "student") {
    await query(
      `INSERT INTO student_profiles (user_id) VALUES (:userId)`,
      { userId: result.insertId }
    );
  } else {
    await query(
      `INSERT INTO landlords (user_id, agency_name, verification_status)
       VALUES (:userId, NULL, 'pending')`,
      { userId: result.insertId }
    );
  }

  const token = signToken({
    userId: result.insertId,
    role: payload.role,
    email: payload.email.toLowerCase(),
  });

  return {
    token,
    user: {
      id: result.insertId,
      fullName: payload.fullName,
      email: payload.email.toLowerCase(),
      role: payload.role,
    },
  };
}

async function login(payload) {
  const rows = await query(
    `SELECT id, full_name, email, password_hash, role
     FROM users
     WHERE email = :email
     LIMIT 1`,
    { email: payload.email.toLowerCase() }
  );

  if (rows.length === 0) {
    throw new AppError("Identifiants invalides", 401);
  }

  const user = rows[0];
  const ok = await bcrypt.compare(payload.password, user.password_hash);
  if (!ok) {
    throw new AppError("Identifiants invalides", 401);
  }

  const token = signToken({
    userId: user.id,
    role: user.role,
    email: user.email,
  });

  return {
    token,
    user: {
      id: user.id,
      fullName: user.full_name,
      email: user.email,
      role: user.role,
    },
  };
}

module.exports = {
  register,
  login,
};
