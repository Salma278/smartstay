"use strict";

require("dotenv").config();

const env = {
  nodeEnv: process.env.NODE_ENV || "development",
  port: Number(process.env.PORT || 8080),
  db: {
    host: process.env.DB_HOST || "127.0.0.1",
    port: Number(process.env.DB_PORT || 3306),
    user: process.env.DB_USER || "root",
    password: process.env.DB_PASSWORD || "",
    database: process.env.DB_NAME || "smartstay_ai",
    connectionLimit: Number(process.env.DB_CONNECTION_LIMIT || 10),
  },
  jwt: {
    secret: process.env.JWT_SECRET || "change-me-in-production",
    expiresIn: process.env.JWT_EXPIRES_IN || "7d",
  },
  llm: {
    provider: process.env.LLM_PROVIDER || "gemini",
    allowFallback: process.env.LLM_ALLOW_FALLBACK !== "false",
  },
  gemini: {
    apiKey: process.env.GEMINI_API_KEY || "",
    model: process.env.GEMINI_MODEL || "gemini-1.5-pro",
    timeoutMs: Number(process.env.GEMINI_TIMEOUT_MS || 20000),
  },
  llama: {
    apiKey: process.env.LLAMA_API_KEY || "",
    baseUrl: process.env.LLAMA_BASE_URL || "https://api.llama.com/compat/v1",
    model: process.env.LLAMA_MODEL || "Llama-4-Maverick-17B-128E-Instruct-FP8",
    timeoutMs: Number(process.env.LLAMA_TIMEOUT_MS || 20000),
  },
  rateLimit: {
    windowMs: Number(process.env.RATE_LIMIT_WINDOW_MS || 15 * 60 * 1000),
    max: Number(process.env.RATE_LIMIT_MAX || 200),
  },
};

module.exports = { env };
