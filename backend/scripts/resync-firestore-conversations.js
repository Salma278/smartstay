#!/usr/bin/env node
"use strict";

const path = require("path");
const { createStrapi } = require("@strapi/strapi");

const backendRoot = path.resolve(__dirname, "..");

const parseArgs = (argv) => {
  const options = {
    batchSize: 100,
    dryRun: false,
    only: "all",
  };

  for (const arg of argv) {
    if (arg === "--dry-run") {
      options.dryRun = true;
      continue;
    }

    if (arg.startsWith("--batch-size=")) {
      options.batchSize = Number(arg.slice("--batch-size=".length)) || 100;
      continue;
    }

    if (arg.startsWith("--only=")) {
      options.only = String(arg.slice("--only=".length) || "all").toLowerCase();
    }
  }

  if (!["all", "conversations", "assistant"].includes(options.only)) {
    throw new Error("--only doit etre: all, conversations ou assistant");
  }

  return options;
};

const shouldRun = (only, target) => only === "all" || only === target;

const main = async () => {
  const options = parseArgs(process.argv.slice(2));
  process.chdir(backendRoot);

  const app = createStrapi({
    appDir: backendRoot,
    distDir: backendRoot,
  });

  await app.load();

  const logger = strapi.log || console;
  const result = {};

  logger.info(
    `[FIRESTORE_RESYNC] demarrage only=${options.only} dryRun=${options.dryRun}`
  );

  if (shouldRun(options.only, "conversations")) {
    result.conversations = await strapi
      .service("api::conversation.conversation")
      .resyncFirestore(options);
  }

  if (shouldRun(options.only, "assistant")) {
    result.assistantConversations = await strapi
      .service("api::agent-ia.agent-ia")
      .resyncFirestore(options);
  }

  logger.info("[FIRESTORE_RESYNC] termine");
  console.log(JSON.stringify(result, null, 2));

  await app.destroy();
};

main().catch(async (error) => {
  console.error("[FIRESTORE_RESYNC] erreur", error);
  if (global.strapi?.destroy) {
    await global.strapi.destroy();
  }
  process.exit(1);
});
