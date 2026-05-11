const colocationService = require("../src/api/colocation/services/colocation");

describe("colocationService.matchColocation", () => {
  const currentUserId = 1;

  beforeEach(() => {
    global.strapi = {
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
                city: "Beja",
                budget: 280,
                logementType: "colocation",
                preferenceLifestyle: "calme",
                preferenceSmoker: false,
                preferenceGender: "male",
                createdAt: "2026-04-28T10:00:00.000Z",
              }),
              findMany: jest.fn().mockResolvedValue([
                {
                  id: 201,
                  user: { id: 2, username: "ahmed" },
                  student: { prenom: "Ahmed", nom: "Ben Ali" },
                  city: "Beja",
                  budget: 280,
                  logementType: "colocation",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: false,
                  preferenceGender: "male",
                  description: "Profile A",
                  status: "active",
                },
                {
                  id: 202,
                  user: { id: 3, username: "karim" },
                  student: { prenom: "Karim", nom: "Mansouri" },
                  city: "Beja",
                  budget: 320,
                  logementType: "studio",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: false,
                  preferenceGender: "mixed",
                  description: "Profile B",
                  status: "active",
                },
                {
                  id: 203,
                  user: { id: 4, username: "yassine" },
                  student: { prenom: "Yassine", nom: "K" },
                  city: "Sfax",
                  budget: 400,
                  logementType: "appartement",
                  preferenceLifestyle: "fetard",
                  preferenceSmoker: true,
                  preferenceGender: "female",
                  description: "Profile C",
                  status: "active",
                },
                {
                  id: 204,
                  user: { id: 5, username: "samir" },
                  student: { prenom: "Samir", nom: "T" },
                  city: "Beja",
                  budget: 400,
                  logementType: "colocation",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: true,
                  preferenceGender: "male",
                  description: "Profile D",
                  status: "active",
                },
                {
                  id: 205,
                  user: { id: 6, username: "walid" },
                  student: { prenom: "Walid", nom: "B" },
                  city: "Beja",
                  budget: 279,
                  logementType: "colocation",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: false,
                  preferenceGender: "mixed",
                  description: "Profile E",
                  status: "active",
                },
                {
                  id: 206,
                  user: { id: 7, username: "houssem" },
                  student: { prenom: "Houssem", nom: "R" },
                  city: "Beja",
                  budget: 281,
                  logementType: "colocation",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: false,
                  preferenceGender: "male",
                  description: "Profile F",
                  status: "active",
                },
                {
                  id: 207,
                  user: { id: 8, username: "amine" },
                  student: { prenom: "Amine", nom: "S" },
                  city: "Beja",
                  budget: 278,
                  logementType: "studio",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: false,
                  preferenceGender: "mixed",
                  description: "Profile G",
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
    delete global.strapi;
  });

  test("applies rule-based score, filters score < 50, sorts desc and limits to top 5", async () => {
    const result = await colocationService.matchColocation(currentUserId);
    const matches = result.matches;

    expect(matches).toHaveLength(5);
    expect(matches.every((item) => item.score >= 50)).toBe(true);

    const scores = matches.map((item) => item.score);
    expect(scores.every((score, index) => index === 0 || score <= scores[index - 1])).toBe(
      true
    );
    expect(scores[0]).toBe(100);

    const ids = matches.map((item) => item.user.id);
    expect(ids).not.toContain(4);
    expect(ids).not.toContain(5);

    expect(matches[0]).toMatchObject({
      user: {
        id: 2,
        city: "Beja",
        budget: 280,
      },
      score: 100,
      reason: expect.any(String),
      adviceStatus: "recommended",
      adviceText: "ننصحك بالcolocation معاه ✅",
      confidenceStatus: "high",
      confidenceLabel: "🔥 Confiance élevée",
    });
    expect(result.topMatch).toEqual(
      expect.objectContaining({
        userId: 2,
        name: expect.any(String),
        score: 100,
        reason: expect.any(String),
        confidenceStatus: "high",
        confidenceLabel: "🔥 Confiance élevée",
      })
    );

    expect(
      matches.every(
        (item) =>
          typeof item.adviceStatus === "string" &&
          ["recommended", "caution", "not_recommended"].includes(item.adviceStatus) &&
          typeof item.adviceText === "string" &&
          item.adviceText.trim().length > 0
      )
    ).toBe(true);
    expect(matches.every((item) => !String(item.reason || "").includes("NaN"))).toBe(true);
  });

  test("returns empty list when no compatible active posts are found", async () => {
    global.strapi.db.query.mockImplementation((uid) => {
      if (uid === "plugin::users-permissions.user") {
        return {
          findOne: jest.fn().mockResolvedValue({ id: currentUserId, username: "u1" }),
        };
      }

      if (uid === "api::colocation-post.colocation-post") {
        return {
          findOne: jest.fn().mockResolvedValue({
            id: 100,
            user: currentUserId,
            city: "Beja",
            budget: 280,
            logementType: "colocation",
            preferenceLifestyle: "calme",
            preferenceSmoker: false,
            preferenceGender: "male",
          }),
          findMany: jest.fn().mockResolvedValue([
            {
              id: 301,
              user: { id: 9, username: "x" },
              city: "Alger",
              budget: 500,
              logementType: "studio",
              preferenceLifestyle: "fetard",
              preferenceSmoker: true,
              preferenceGender: "female",
              description: "Low compatibility",
            },
          ]),
        };
      }

      return { findOne: jest.fn().mockResolvedValue(null) };
    });

    const result = await colocationService.matchColocation(currentUserId);
    expect(result).toEqual({ matches: [] });
    expect(result.topMatch).toBeUndefined();
  });

  test("returns a match for structured preferences (jendouba, budget 2, calme, colocation, non fumeur)", async () => {
    global.strapi.db.query.mockImplementation((uid) => {
      if (uid === "plugin::users-permissions.user") {
        return {
          findOne: jest.fn().mockResolvedValue({ id: currentUserId, username: "u1" }),
        };
      }

      if (uid === "api::etudiant.etudiant") {
        return {
          findOne: jest.fn().mockResolvedValue({
            id: 10,
            user: { id: currentUserId },
            address: "jendouba",
            budget: 2,
            preferenceLifestyle: "calme",
            preferenceLogementType: "colocation",
            preferenceSmoker: false,
            preferences: "calme + femme + chambre + non fumeur",
          }),
        };
      }

      if (uid === "api::colocation-post.colocation-post") {
        return {
          findOne: jest.fn().mockResolvedValue(null),
          findMany: jest.fn().mockResolvedValue([
            {
              id: 401,
              user: { id: 21, username: "match-user" },
              student: { prenom: "Match", nom: "User" },
              city: "jendouba",
              budget: 2,
              logementType: "colocation",
              preferenceLifestyle: "calme",
              preferenceSmoker: false,
              status: "active",
            },
          ]),
        };
      }

      return { findOne: jest.fn().mockResolvedValue(null) };
    });

    const result = await colocationService.matchColocation(currentUserId);
    expect(result.matches).toHaveLength(1);
    expect(result.matches[0].score).toBeGreaterThanOrEqual(50);
    expect(result.matches[0]).toEqual(
      expect.objectContaining({
        reason: expect.any(String),
        user: expect.objectContaining({
          id: 21,
          city: "jendouba",
          budget: 2,
          lifestyle: "Calme",
          logementType: "Colocation",
          smoker: false,
        }),
      })
    );
  });
});
