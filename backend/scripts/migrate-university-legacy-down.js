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

const main = async () => {
  const knex = knexFactory(getKnexConfig());
  try {
    if (!fs.existsSync(BACKUP_DIR)) {
      throw new Error("Aucun backup trouvé");
    }
    const files = fs
      .readdirSync(BACKUP_DIR)
      .filter((name) => name.startsWith("university-legacy-up-") && name.endsWith(".json"))
      .sort();
    if (!files.length) {
      throw new Error("Aucun fichier backup de migration trouvé");
    }
    const latest = files[files.length - 1];
    const backup = JSON.parse(
      fs.readFileSync(path.join(BACKUP_DIR, latest), "utf8")
    );
    const relationColumn = backup.relationColumn;
    const rows = Array.isArray(backup.rows) ? backup.rows : [];

    for (const item of rows) {
      await knex("etudiants")
        .where({ id: item.etudiantId })
        .update({ [relationColumn]: item.previousUniversityRelationId });
    }
    console.log(`Rollback terminé à partir de ${latest}. ${rows.length} profils restaurés.`);
  } finally {
    await knex.destroy();
  }
};

main().catch((error) => {
  console.error("Rollback échoué:", error.message);
  process.exit(1);
});
