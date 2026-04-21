"use strict";

const { app } = require("./app");
const { env } = require("./config/env");
const { pool } = require("./config/db");
const { logger } = require("./utils/logger");

async function bootstrap() {
  try {
    const conn = await pool.getConnection();
    await conn.ping();
    conn.release();

    app.listen(env.port, () => {
      logger.info(`Server started on port ${env.port}`);
    });
  } catch (error) {
    logger.error("Failed to start server", { error: error.message });
    process.exit(1);
  }
}

bootstrap();
