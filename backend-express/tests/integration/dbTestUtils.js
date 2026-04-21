"use strict";

const fs = require("node:fs");
const path = require("node:path");
const mysql = require("mysql2/promise");

function getTestConfig() {
  return {
    host: process.env.TEST_DB_HOST || process.env.DB_HOST || "127.0.0.1",
    port: Number(process.env.TEST_DB_PORT || process.env.DB_PORT || 3306),
    user: process.env.TEST_DB_USER || process.env.DB_USER || "root",
    password: process.env.TEST_DB_PASSWORD || process.env.DB_PASSWORD || "",
    database: process.env.TEST_DB_NAME || "smartstay_ai_test",
  };
}

async function initializeTestDatabase() {
  const cfg = getTestConfig();
  const schemaPath = path.resolve(__dirname, "../../sql/001_init_schema.sql");
  let schemaSql = fs.readFileSync(schemaPath, "utf8");

  schemaSql = schemaSql.replace(
    /CREATE DATABASE IF NOT EXISTS\s+smartstay_ai[\s\S]*?;/i,
    `CREATE DATABASE IF NOT EXISTS \`${cfg.database}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;`
  );
  schemaSql = schemaSql.replace(/USE\s+smartstay_ai\s*;/i, `USE \`${cfg.database}\`;`);

  const adminConn = await mysql.createConnection({
    host: cfg.host,
    port: cfg.port,
    user: cfg.user,
    password: cfg.password,
    multipleStatements: true,
  });

  try {
    await adminConn.query(schemaSql);
  } finally {
    await adminConn.end();
  }
}

async function createTestPool() {
  const cfg = getTestConfig();
  return mysql.createPool({
    host: cfg.host,
    port: cfg.port,
    user: cfg.user,
    password: cfg.password,
    database: cfg.database,
    waitForConnections: true,
    connectionLimit: 5,
    namedPlaceholders: true,
    charset: "utf8mb4",
  });
}

async function clearTestData(pool) {
  const tables = [
    "ai_logs",
    "search_history",
    "messages",
    "conversation_participants",
    "conversations",
    "roommate_matches",
    "roommate_profiles",
    "favorites",
    "property_images",
    "reviews",
    "properties",
    "landlords",
    "student_profiles",
    "users",
  ];

  const conn = await pool.getConnection();
  try {
    await conn.query("SET FOREIGN_KEY_CHECKS = 0");
    for (const table of tables) {
      await conn.query(`TRUNCATE TABLE ${table}`);
    }
    await conn.query("SET FOREIGN_KEY_CHECKS = 1");
  } finally {
    conn.release();
  }
}

module.exports = {
  initializeTestDatabase,
  createTestPool,
  clearTestData,
  getTestConfig,
};
