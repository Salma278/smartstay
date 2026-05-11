"use strict";

const fs = require("fs");
const path = require("path");
let knexFactory;

try {
  // eslint-disable-next-line import/no-extraneous-dependencies, global-require
  knexFactory = require("knex");
} catch (error) {
  console.error("knex introuvable. Lance `npm install` puis réessaie.");
  process.exit(1);
}

try {
  // eslint-disable-next-line global-require
  require("dotenv").config();
} catch (_) {}

const BACKUP_DIR = path.join(__dirname, "migration-backups");

const getKnexConfig = () => {
  const client = process.env.DATABASE_CLIENT || "sqlite";
  if (client === "mysql") {
    return {
      client: "mysql2",
      connection: {
        host: process.env.DATABASE_HOST || "localhost",
        port: Number(process.env.DATABASE_PORT || 3306),
        user: process.env.DATABASE_USERNAME || "strapi",
        password: process.env.DATABASE_PASSWORD || "strapi",
        database: process.env.DATABASE_NAME || "strapi",
      },
    };
  }
  if (client === "postgres") {
    return {
      client: "pg",
      connection: {
        host: process.env.DATABASE_HOST || "localhost",
        port: Number(process.env.DATABASE_PORT || 5432),
        user: process.env.DATABASE_USERNAME || "strapi",
        password: process.env.DATABASE_PASSWORD || "strapi",
        database: process.env.DATABASE_NAME || "strapi",
      },
    };
  }
  return {
    client: "sqlite3",
    connection: {
      filename: path.join(
        __dirname,
        "..",
        process.env.DATABASE_FILENAME || ".tmp/data.db"
      ),
    },
    useNullAsDefault: true,
  };
};

const normalize = (value) =>
  String(value || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim();

const main = async () => {
  const knex = knexFactory(getKnexConfig());
  const ts = new Date().toISOString().replace(/[:.]/g, "-");
  try {
    const hasEtudiants = await knex.schema.hasTable("etudiants");
    const hasUniversities = await knex.schema.hasTable("universities");
    if (!hasEtudiants || !hasUniversities) {
      throw new Error("Tables etudiants/universities introuvables");
    }

    const hasLegacyUniversity = await knex.schema.hasColumn("etudiants", "university");
    const hasRelationColumn =
      (await knex.schema.hasColumn("etudiants", "university_relation_id")) ||
      (await knex.schema.hasColumn("etudiants", "university_id"));
    if (!hasLegacyUniversity || !hasRelationColumn) {
      throw new Error(
        "Colonnes attendues introuvables (university + university_relation_id|university_id)"
      );
    }

    const relationColumn = (await knex.schema.hasColumn("etudiants", "university_relation_id"))
      ? "university_relation_id"
      : "university_id";

    const etudiants = await knex("etudiants").select("id", "university", relationColumn);
    const universities = await knex("universities").select("id", "name");
    const byName = new Map(universities.map((u) => [normalize(u.name), u.id]));

    const backupRows = [];
    for (const row of etudiants) {
      if (row[relationColumn]) continue;
      const rawName = row.university;
      if (!rawName) continue;
      const matchedId = byName.get(normalize(rawName));
      if (!matchedId) continue;
      backupRows.push({
        etudiantId: row.id,
        previousUniversityRelationId: row[relationColumn] || null,
        previousUniversityLegacy: row.university || null,
        newUniversityRelationId: matchedId,
      });
      await knex("etudiants")
        .where({ id: row.id })
        .update({ [relationColumn]: matchedId });
    }

    if (!fs.existsSync(BACKUP_DIR)) fs.mkdirSync(BACKUP_DIR, { recursive: true });
    const backupPath = path.join(BACKUP_DIR, `university-legacy-up-${ts}.json`);
    fs.writeFileSync(backupPath, JSON.stringify({ relationColumn, rows: backupRows }, null, 2));

    console.log(
      `Migration terminée. ${backupRows.length} profils mis à jour. Backup: ${backupPath}`
    );
  } finally {
    await knex.destroy();
  }
};

main().catch((error) => {
  console.error("Migration échouée:", error.message);
  process.exit(1);
});
