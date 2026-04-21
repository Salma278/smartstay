"use strict";

process.env.NODE_ENV = "test";
process.env.DB_HOST = process.env.TEST_DB_HOST || process.env.DB_HOST || "127.0.0.1";
process.env.DB_PORT = String(process.env.TEST_DB_PORT || process.env.DB_PORT || 3306);
process.env.DB_USER = process.env.TEST_DB_USER || process.env.DB_USER || "root";
process.env.DB_PASSWORD = process.env.TEST_DB_PASSWORD || process.env.DB_PASSWORD || "";
process.env.DB_NAME = process.env.TEST_DB_NAME || "smartstay_ai_test";
process.env.JWT_SECRET = process.env.JWT_SECRET || "smartstay-test-secret";
process.env.LLM_ALLOW_FALLBACK = process.env.LLM_ALLOW_FALLBACK || "true";

const request = require("supertest");
const {
  initializeTestDatabase,
  createTestPool,
  clearTestData,
} = require("./dbTestUtils");
const { app } = require("../../src/app");
const { pool: appPool } = require("../../src/config/db");

const runDbTests = process.env.RUN_DB_TESTS === "true";
const describeDb = runDbTests ? describe : describe.skip;

describeDb("Integration API + MySQL", () => {
  let cleanupPool;

  beforeAll(async () => {
    await initializeTestDatabase();
    cleanupPool = await createTestPool();
  });

  beforeEach(async () => {
    await clearTestData(cleanupPool);
  });

  afterAll(async () => {
    if (cleanupPool) {
      await cleanupPool.end();
    }
    await appPool.end();
  });

  async function registerAndLogin(payload) {
    const registerRes = await request(app).post("/api/auth/register").send(payload);
    expect(registerRes.status).toBe(201);

    const loginRes = await request(app).post("/api/auth/login").send({
      email: payload.email,
      password: payload.password,
    });
    expect(loginRes.status).toBe(200);

    return {
      user: registerRes.body.data.user,
      token: loginRes.body.data.token,
    };
  }

  test("register/login/profile flow", async () => {
    const student = await registerAndLogin({
      fullName: "Amira Ben Salah",
      email: "amira.integration@etu.tn",
      password: "StrongPass123",
      role: "student",
    });

    const meRes = await request(app)
      .get("/api/users/me")
      .set("Authorization", `Bearer ${student.token}`);

    expect(meRes.status).toBe(200);
    expect(meRes.body.success).toBe(true);
    expect(meRes.body.data.user.email).toBe("amira.integration@etu.tn");
    expect(meRes.body.data.studentProfile).toBeTruthy();
  });

  test("landlord can add property, student can list and favorite", async () => {
    const landlord = await registerAndLogin({
      fullName: "Owner One",
      email: "owner.integration@smartstay.tn",
      password: "StrongPass123",
      role: "landlord",
    });

    const student = await registerAndLogin({
      fullName: "Student One",
      email: "student.integration@etu.tn",
      password: "StrongPass123",
      role: "student",
    });

    const createPropertyRes = await request(app)
      .post("/api/properties")
      .set("Authorization", `Bearer ${landlord.token}`)
      .send({
        title: "Studio proche ISI",
        description: "Studio meuble, propre, proche des transports et de l'universite.",
        city: "Le Kef",
        address: "Rue de la Republique",
        latitude: 36.182,
        longitude: 8.714,
        rentMonthly: 380,
        currency: "TND",
        housingType: "studio",
        roomsCount: 1,
        availableFrom: "2026-05-10",
        isFurnished: true,
        allowsSmoking: false,
        allowsPets: false,
        nearUniversityKm: 1.2,
        suspiciousScore: 5,
      });

    expect(createPropertyRes.status).toBe(201);
    expect(createPropertyRes.body.data.id).toBeDefined();

    const listRes = await request(app).get("/api/properties?city=Le%20Kef&maxBudget=400");
    expect(listRes.status).toBe(200);
    expect(Array.isArray(listRes.body.data)).toBe(true);
    expect(listRes.body.data.length).toBeGreaterThanOrEqual(1);

    const propertyId = createPropertyRes.body.data.id;
    const favoriteRes = await request(app)
      .post(`/api/properties/${propertyId}/favorite`)
      .set("Authorization", `Bearer ${student.token}`)
      .send({});

    expect(favoriteRes.status).toBe(201);
    expect(favoriteRes.body.data.favorited).toBe(true);
  });

  test("roommate profile and search flow", async () => {
    const s1 = await registerAndLogin({
      fullName: "Student Match A",
      email: "matcha.integration@etu.tn",
      password: "StrongPass123",
      role: "student",
    });

    const s2 = await registerAndLogin({
      fullName: "Student Match B",
      email: "matchb.integration@etu.tn",
      password: "StrongPass123",
      role: "student",
    });

    const payloadA = {
      budgetMax: 450,
      preferredCity: "Le Kef",
      genderPreference: "any",
      smoking: false,
      cleanlinessLevel: "high",
      scheduleType: "mixed",
      bio: "Calme et serieuse",
    };

    const payloadB = {
      budgetMax: 430,
      preferredCity: "Le Kef",
      genderPreference: "any",
      smoking: false,
      cleanlinessLevel: "high",
      scheduleType: "mixed",
      bio: "Etudiante en informatique",
    };

    const profileARes = await request(app)
      .post("/api/roommates/profile")
      .set("Authorization", `Bearer ${s1.token}`)
      .send(payloadA);
    expect(profileARes.status).toBe(201);

    const profileBRes = await request(app)
      .post("/api/roommates/profile")
      .set("Authorization", `Bearer ${s2.token}`)
      .send(payloadB);
    expect(profileBRes.status).toBe(201);

    const searchRes = await request(app)
      .get("/api/roommates/search?city=Le%20Kef&maxBudget=500&smokingPreference=false")
      .set("Authorization", `Bearer ${s1.token}`);

    expect(searchRes.status).toBe(200);
    expect(Array.isArray(searchRes.body.data)).toBe(true);
    expect(searchRes.body.data.length).toBeGreaterThanOrEqual(1);
    expect(searchRes.body.data[0].compatibilityScore).toBeDefined();
  });

  test("messaging conversation and messages flow", async () => {
    const landlord = await registerAndLogin({
      fullName: "Owner Chat",
      email: "ownerchat.integration@smartstay.tn",
      password: "StrongPass123",
      role: "landlord",
    });

    const student = await registerAndLogin({
      fullName: "Student Chat",
      email: "studentchat.integration@etu.tn",
      password: "StrongPass123",
      role: "student",
    });

    const createConversationRes = await request(app)
      .post("/api/messaging/conversations")
      .set("Authorization", `Bearer ${student.token}`)
      .send({ participantUserId: landlord.user.id, propertyId: null });

    expect(createConversationRes.status).toBe(201);
    const conversationId = createConversationRes.body.data.id;

    const sendRes = await request(app)
      .post("/api/messaging/messages")
      .set("Authorization", `Bearer ${student.token}`)
      .send({ conversationId, content: "Bonjour, le logement est-il toujours disponible ?" });

    expect(sendRes.status).toBe(201);

    const listConversationsRes = await request(app)
      .get("/api/messaging/conversations")
      .set("Authorization", `Bearer ${student.token}`);
    expect(listConversationsRes.status).toBe(200);
    expect(listConversationsRes.body.data.length).toBeGreaterThanOrEqual(1);

    const messagesRes = await request(app)
      .get(`/api/messaging/conversations/${conversationId}/messages`)
      .set("Authorization", `Bearer ${student.token}`);

    expect(messagesRes.status).toBe(200);
    expect(messagesRes.body.data.messages.length).toBeGreaterThanOrEqual(1);
  });

  test("ai recommendation and history flow", async () => {
    const landlord = await registerAndLogin({
      fullName: "Owner IA",
      email: "owneria.integration@smartstay.tn",
      password: "StrongPass123",
      role: "landlord",
    });

    const student = await registerAndLogin({
      fullName: "Student IA",
      email: "studentia.integration@etu.tn",
      password: "StrongPass123",
      role: "student",
    });

    const propertyRes = await request(app)
      .post("/api/properties")
      .set("Authorization", `Bearer ${landlord.token}`)
      .send({
        title: "Studio IA Test",
        description: "Studio equipe, calme, proche universite",
        city: "Le Kef",
        address: "Rue IA",
        latitude: 36.18,
        longitude: 8.71,
        rentMonthly: 350,
        currency: "TND",
        housingType: "studio",
        roomsCount: 1,
        availableFrom: "2026-05-01",
        isFurnished: true,
        allowsSmoking: false,
        allowsPets: false,
        nearUniversityKm: 1.1,
        suspiciousScore: 0,
      });

    expect(propertyRes.status).toBe(201);

    const recommendRes = await request(app)
      .post("/api/ai/recommend-housing")
      .set("Authorization", `Bearer ${student.token}`)
      .send({
        query: "Je cherche un studio a moins de 400 dinars pres de l'ISI Kef",
        city: "Le Kef",
        maxBudget: 400,
        housingType: "studio",
        limit: 5,
      });

    expect(recommendRes.status).toBe(200);
    expect(recommendRes.body.success).toBe(true);
    expect(recommendRes.body.data.recommendations.length).toBeGreaterThanOrEqual(1);
    expect(recommendRes.body.data.recommendations[0].relevanceScore).toBeDefined();

    const historyRes = await request(app)
      .get("/api/ai/history?limit=10")
      .set("Authorization", `Bearer ${student.token}`);

    expect(historyRes.status).toBe(200);
    expect(Array.isArray(historyRes.body.data)).toBe(true);
    expect(historyRes.body.data.length).toBeGreaterThanOrEqual(1);
    expect(historyRes.body.data[0].endpoint).toBe("/api/ai/recommend-housing");
  });
});
