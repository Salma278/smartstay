const colocationService = require("../src/api/colocation/services/colocation");

describe("colocationService.matchColocation Gemini fallback", () => {
  const currentUserId = 1;
  const originalGoogleApiKey = process.env.GOOGLE_API_KEY;

  beforeEach(() => {
    jest.resetModules();
    delete process.env.GOOGLE_API_KEY;

    global.strapi = {
      log: {
        warn: jest.fn(),
        error: jest.fn(),
        info: jest.fn(),
      },
      db: {
        query: jest.fn((uid) => {
          if (uid === "plugin::users-permissions.user") {
            return {
              findOne: jest.fn().mockResolvedValue({
                id: currentUserId,
                username: "current-user",
              }),
            };
          }

          if (uid === "api::colocation-post.colocation-post") {
            return {
              findOne: jest.fn().mockResolvedValue({
                id: 100,
                user: currentUserId,
                city: "Tunis",
                budget: 500,
                logementType: "colocation",
                preferenceLifestyle: "calme",
                preferenceSmoker: false,
                createdAt: "2026-04-29T10:00:00.000Z",
              }),
              findMany: jest.fn().mockResolvedValue([
                {
                  id: 201,
                  user: { id: 2, username: "ahmed" },
                  student: { prenom: "Ahmed", nom: "B" },
                  city: "Tunis",
                  budget: 500,
                  logementType: "colocation",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: false,
                  status: "active",
                },
                {
                  id: 202,
                  user: { id: 3, username: "karim" },
                  student: { prenom: "Karim", nom: "M" },
                  city: "Tunis",
                  budget: 525,
                  logementType: "colocation",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: false,
                  status: "active",
                },
                {
                  id: 203,
                  user: { id: 4, username: "samir" },
                  student: { prenom: "Samir", nom: "S" },
                  city: "Sousse",
                  budget: 520,
                  logementType: "studio",
                  preferenceLifestyle: "sociable",
                  preferenceSmoker: false,
                  status: "active",
                },
              ]),
            };
          }

          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    if (originalGoogleApiKey) {
      process.env.GOOGLE_API_KEY = originalGoogleApiKey;
    } else {
      delete process.env.GOOGLE_API_KEY;
    }
    delete global.strapi;
  });

  test("does not crash without GOOGLE_API_KEY and always returns score + fallback reason sorted DESC", async () => {
    const result = await colocationService.matchColocation(currentUserId);

    expect(result).toHaveProperty("matches");
    expect(Array.isArray(result.matches)).toBe(true);
    expect(result.matches.length).toBeGreaterThan(0);

    expect(
      result.matches.every(
        (item) =>
          typeof item.score === "number" &&
          Number.isFinite(item.score) &&
          typeof item.reason === "string" &&
          item.reason.trim().length > 0 &&
          typeof item.adviceStatus === "string" &&
          ["recommended", "caution", "not_recommended"].includes(item.adviceStatus) &&
          typeof item.adviceText === "string" &&
          item.adviceText.trim().length > 0
      )
    ).toBe(true);

    const scores = result.matches.map((item) => item.score);
    expect(scores.every((score, index) => index === 0 || score <= scores[index - 1])).toBe(
      true
    );
  });
});
