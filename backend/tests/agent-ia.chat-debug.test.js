jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

describe("agentIAService.chat debug + safety", () => {
  const user = { id: 7 };

  const buildStrapi = ({ logements = [], matches = [] } = {}) => ({
    db: {
      query: jest.fn((uid) => {
        if (uid === "api::etudiant.etudiant") {
          return {
            findOne: jest.fn().mockResolvedValue({
              id: 10,
              user: { id: 7, username: "student7" },
              budget: 600,
              address: "Tunis",
              preferences: { lifestyle: "calme" },
            }),
          };
        }
        return { findOne: jest.fn().mockResolvedValue(null) };
      }),
    },
    service: jest.fn((uid) => {
      if (uid === "api::logement.logement") {
        return {
          find: jest.fn().mockResolvedValue({ data: logements, meta: {} }),
        };
      }
      return null;
    }),
    log: {
      info: jest.fn(),
      warn: jest.fn(),
      error: jest.fn(),
    },
    __matches: matches,
  });

  afterEach(() => {
    jest.resetModules();
    jest.resetAllMocks();
    delete process.env.GOOGLE_API_KEY;
    delete global.strapi;
  });

  test("Gemini ON => aiUsed true and safe response fields", async () => {
    process.env.GOOGLE_API_KEY = "test-google-key";

    const generateContent = jest.fn().mockResolvedValue({
      response: { text: () => "Salem, hedha logement behi 3lik. T7eb options okhra?" },
    });
    const getGenerativeModel = jest.fn(() => ({ generateContent }));
    const GoogleGenerativeAI = jest.fn(() => ({ getGenerativeModel }));

    jest.doMock(
      "@google/generative-ai",
      () => ({ GoogleGenerativeAI }),
      { virtual: true }
    );
    jest.doMock("../src/api/colocation/services/colocation", () => ({
      matchColocation: jest.fn().mockResolvedValue({ matches: [] }),
    }));

    global.strapi = buildStrapi({
      logements: [{ id: 1, title: "Studio", city: "Tunis", price: 550 }],
    });

    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "je cherche logement studio" });

    expect(result).toEqual(
      expect.objectContaining({
        reply: expect.any(String),
        logements: expect.any(Array),
        matches: expect.any(Array),
        intent: "SEARCH_LOGEMENT",
        aiUsed: true,
      })
    );
  });

  test("Gemini OFF => aiUsed false and fallback", async () => {
    jest.doMock("../src/api/colocation/services/colocation", () => ({
      matchColocation: jest.fn().mockResolvedValue({ matches: [] }),
    }));
    global.strapi = buildStrapi({
      logements: [{ id: 1, title: "Studio", city: "Tunis", price: 550 }],
    });

    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "je cherche logement studio" });

    expect(result.aiUsed).toBe(false);
    expect(result.reply).toEqual(expect.any(String));
    expect(Array.isArray(result.logements)).toBe(true);
    expect(Array.isArray(result.matches)).toBe(true);
  });

  test("empty results returns helpful suggestion message", async () => {
    jest.doMock("../src/api/colocation/services/colocation", () => ({
      matchColocation: jest.fn().mockResolvedValue({ matches: [] }),
    }));
    global.strapi = buildStrapi({ logements: [] });

    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "cherche logement" });

    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(result.aiUsed).toBe(false);
    expect(result.reply.toLowerCase()).toContain("je n'ai pas trouvé");
  });

  test("mixed message (logement + coloc) asks follow-up question", async () => {
    const matchColocation = jest.fn().mockResolvedValue({ matches: [] });
    jest.doMock("../src/api/colocation/services/colocation", () => ({
      matchColocation,
    }));
    global.strapi = buildStrapi({
      logements: [{ id: 1, title: "Studio", city: "Tunis", price: 550 }],
    });

    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, {
      message: "je veux logement et colocation compatible",
    });

    expect(result.intent).toBe("GENERAL");
    expect(result.aiUsed).toBe(false);
    expect(result.reply.toLowerCase()).toContain("tu veux");
    expect(matchColocation).not.toHaveBeenCalled();
  });
});
