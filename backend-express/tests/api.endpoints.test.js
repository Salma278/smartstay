"use strict";

const request = require("supertest");
const { signToken } = require("../src/utils/jwt");

jest.mock("../src/modules/auth/auth.service", () => ({
  register: jest.fn(),
  login: jest.fn(),
}));

jest.mock("../src/modules/users/users.service", () => ({
  getMyProfile: jest.fn(),
}));

jest.mock("../src/modules/properties/properties.service", () => ({
  addProperty: jest.fn(),
  listProperties: jest.fn(),
  getPropertyById: jest.fn(),
  addFavorite: jest.fn(),
}));

jest.mock("../src/modules/roommates/roommates.service", () => ({
  upsertRoommateProfile: jest.fn(),
  searchRoommates: jest.fn(),
  saveRoommateMatches: jest.fn(),
}));

jest.mock("../src/modules/messaging/messaging.service", () => ({
  createConversation: jest.fn(),
  sendMessage: jest.fn(),
  listConversations: jest.fn(),
  getConversationMessages: jest.fn(),
}));

jest.mock("../src/modules/ai/ai.service", () => ({
  chat: jest.fn(),
  recommendHousing: jest.fn(),
  recommendRoommates: jest.fn(),
  compareProperties: jest.fn(),
  generateMessage: jest.fn(),
  analyzeListing: jest.fn(),
  getRecommendationHistory: jest.fn(),
}));

const authService = require("../src/modules/auth/auth.service");
const usersService = require("../src/modules/users/users.service");
const propertiesService = require("../src/modules/properties/properties.service");
const roommatesService = require("../src/modules/roommates/roommates.service");
const messagingService = require("../src/modules/messaging/messaging.service");
const aiService = require("../src/modules/ai/ai.service");
const { app } = require("../src/app");

function buildToken(overrides = {}) {
  return signToken({
    userId: 77,
    role: "student",
    email: "student@smartstay.tn",
    ...overrides,
  });
}

describe("API endpoints", () => {
  beforeAll(() => {
    jest.spyOn(console, "error").mockImplementation(() => {});
  });

  afterAll(() => {
    console.error.mockRestore();
  });

  beforeEach(() => {
    jest.clearAllMocks();
  });

  describe("Auth", () => {
    test("POST /api/auth/register returns 201", async () => {
      authService.register.mockResolvedValue({
        token: "jwt-token",
        user: { id: 1, fullName: "Amira Ben Salah", email: "amira@etu.tn", role: "student" },
      });

      const res = await request(app).post("/api/auth/register").send({
        fullName: "Amira Ben Salah",
        email: "amira@etu.tn",
        password: "StrongPass123",
        role: "student",
      });

      expect(res.status).toBe(201);
      expect(res.body.success).toBe(true);
      expect(authService.register).toHaveBeenCalledTimes(1);
    });

    test("POST /api/auth/login validates payload", async () => {
      const res = await request(app).post("/api/auth/login").send({
        email: "not-an-email",
        password: "12345678",
      });

      expect(res.status).toBe(400);
      expect(res.body.success).toBe(false);
    });
  });

  describe("Users", () => {
    test("GET /api/users/me requires JWT and returns profile", async () => {
      usersService.getMyProfile.mockResolvedValue({ user: { id: 77, full_name: "Student" } });

      const res = await request(app)
        .get("/api/users/me")
        .set("Authorization", `Bearer ${buildToken()}`);

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(usersService.getMyProfile).toHaveBeenCalledWith(77);
    });

    test("GET /api/users/me without token returns 401", async () => {
      const res = await request(app).get("/api/users/me");
      expect(res.status).toBe(401);
    });
  });

  describe("Properties", () => {
    test("GET /api/properties lists properties", async () => {
      propertiesService.listProperties.mockResolvedValue([{ id: 1, title: "Studio" }]);

      const res = await request(app).get("/api/properties?city=Le%20Kef&maxBudget=400");

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(propertiesService.listProperties).toHaveBeenCalledWith(
        expect.objectContaining({ city: "Le Kef", maxBudget: 400 })
      );
    });

    test("POST /api/properties creates property for authenticated landlord", async () => {
      propertiesService.addProperty.mockResolvedValue({ id: 10, title: "Appartement 2p" });

      const payload = {
        title: "Appartement 2p",
        description: "Appartement propre et lumineux proche universite",
        city: "Le Kef",
        address: "Rue du centre",
        latitude: 36.18,
        longitude: 8.71,
        rentMonthly: 390,
        currency: "TND",
        housingType: "apartment",
        roomsCount: 2,
        availableFrom: "2026-05-10",
        isFurnished: true,
        allowsSmoking: false,
        allowsPets: false,
        nearUniversityKm: 1.5,
        suspiciousScore: 5,
      };

      const res = await request(app)
        .post("/api/properties")
        .set("Authorization", `Bearer ${buildToken({ role: "landlord" })}`)
        .send(payload);

      expect(res.status).toBe(201);
      expect(res.body.success).toBe(true);
      expect(propertiesService.addProperty).toHaveBeenCalledWith(
        77,
        expect.objectContaining({
          ...payload,
          availableFrom: expect.any(Date),
        })
      );
    });
  });

  describe("Roommates", () => {
    test("GET /api/roommates/search returns candidates and saves matches", async () => {
      const candidates = [{ student_profile_id: 2, compatibilityScore: 88 }];
      roommatesService.searchRoommates.mockResolvedValue(candidates);
      roommatesService.saveRoommateMatches.mockResolvedValue();

      const res = await request(app)
        .get("/api/roommates/search?city=Le%20Kef&maxBudget=400&smokingPreference=false")
        .set("Authorization", `Bearer ${buildToken()}`);

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(roommatesService.searchRoommates).toHaveBeenCalledWith(
        77,
        expect.objectContaining({ city: "Le Kef", maxBudget: 400, smokingPreference: false })
      );
      expect(roommatesService.saveRoommateMatches).toHaveBeenCalledWith(77, candidates);
    });
  });

  describe("Messaging", () => {
    test("POST /api/messaging/messages sends a message", async () => {
      messagingService.sendMessage.mockResolvedValue({ id: 11, conversation_id: 5, content: "Bonjour" });

      const res = await request(app)
        .post("/api/messaging/messages")
        .set("Authorization", `Bearer ${buildToken()}`)
        .send({ conversationId: 5, content: "Bonjour" });

      expect(res.status).toBe(201);
      expect(res.body.success).toBe(true);
      expect(messagingService.sendMessage).toHaveBeenCalledWith(77, {
        conversationId: 5,
        content: "Bonjour",
      });
    });
  });

  describe("AI", () => {
    test("POST /api/ai/chat returns assistant payload", async () => {
      aiService.chat.mockResolvedValue({
        intent: "recommend_housing",
        message: "Voici des recommandations.",
      });

      const res = await request(app)
        .post("/api/ai/chat")
        .set("Authorization", `Bearer ${buildToken()}`)
        .send({ message: "Je cherche un studio a 400" });

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(aiService.chat).toHaveBeenCalledWith(77, {
        message: "Je cherche un studio a 400",
      });
    });

    test("POST /api/ai/recommend-housing validates body", async () => {
      const res = await request(app)
        .post("/api/ai/recommend-housing")
        .set("Authorization", `Bearer ${buildToken()}`)
        .send({ maxBudget: -10 });

      expect(res.status).toBe(400);
      expect(res.body.success).toBe(false);
    });

    test("GET /api/ai/history returns recommendation history", async () => {
      aiService.getRecommendationHistory.mockResolvedValue([
        { id: 1, endpoint: "/api/ai/recommend-housing", model_name: "gemini" },
      ]);

      const res = await request(app)
        .get("/api/ai/history?limit=10")
        .set("Authorization", `Bearer ${buildToken()}`);

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(aiService.getRecommendationHistory).toHaveBeenCalledWith(77, { limit: 10 });
    });
  });
});
