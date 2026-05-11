// Test case for Salma Hamdi matching bug
// Verificar que Salma Hamdi debe mostrar 100% de compatibilidad

const colocationService = require("../src/api/colocation/services/colocation");

describe("Colocation Matching - Salma Hamdi Bug Fix", () => {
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

          if (uid === "api::etudiant.etudiant") {
            return {
              findOne: jest.fn((options) => {
                const where = options?.where;
                if (where?.user === currentUserId) {
                  // Current user profile
                  return Promise.resolve({
                    id: 100,
                    nom: "Current",
                    prenom: "User",
                    user: { id: currentUserId, username: "current-user" },
                    address: "Jendouba",
                    budget: 2,
                    preferenceLifestyle: "calme",
                    preferenceSmoker: false,
                    preferenceGender: "female",
                    preferenceLogementType: "chambre",
                    preferences: "Femme uniquement, non fumeur",
                    gender: "female",
                  });
                }
                return Promise.resolve(null);
              }),
            };
          }

          if (uid === "api::colocation-post.colocation-post") {
            return {
              findOne: jest.fn().mockResolvedValue({
                id: 100,
                user: currentUserId,
                city: "Jendouba",
                budget: 2,
                logementType: "chambre",
                preferenceLifestyle: "calme",
                preferenceSmoker: false,
                preferenceGender: "female",
                createdAt: "2026-04-28T10:00:00.000Z",
              }),
              findMany: jest.fn().mockResolvedValue([
                {
                  id: 201,
                  user: { id: 2, username: "salma-hamdi" },
                  student: {
                    id: 101,
                    prenom: "Salma",
                    nom: "Hamdi",
                    gender: "female",
                    address: "Jendouba",
                    budget: 2,
                    preferenceLifestyle: "calme",
                    preferenceSmoker: false,
                    preferenceGender: "female",
                    preferenceLogementType: "chambre",
                    preferences: "Femme uniquement, non fumeur",
                  },
                  // Note: These colocation-post fields might be null or have different values
                  city: "Jendouba",
                  budget: 2,
                  logementType: "chambre",
                  preferenceLifestyle: "calme",
                  preferenceSmoker: false,
                  preferenceGender: "female",
                  description: "Salma Hamdi profile",
                  status: "active",
                },
              ]),
            };
          }

          if (uid === "api::review.review") {
            return {
              findMany: jest.fn().mockResolvedValue([]),
            };
          }

          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      log: {
        info: jest.fn(),
        warn: jest.fn(),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("Salma Hamdi should have 100% compatibility score", async () => {
    console.log("=== Testing Salma Hamdi matching ===");
    const result = await colocationService.matchColocation(currentUserId);
    const matches = result.matches;

    console.log("Matches:", JSON.stringify(matches, null, 2));

    // Should have at least one match (Salma Hamdi)
    expect(matches.length).toBeGreaterThan(0);

    const salmaMatch = matches.find((m) => m.name && m.name.includes("Salma"));
    expect(salmaMatch).toBeDefined();

    if (salmaMatch) {
      console.log("Salma Hamdi score:", salmaMatch.score);
      console.log("Salma Hamdi advice:", salmaMatch.adviceText);
      console.log("Salma Hamdi reason:", salmaMatch.reason);

      // The bug was showing 0%, it should be 100%
      expect(salmaMatch.score).toBe(100);
      expect(salmaMatch.adviceStatus).toBe("recommended");
      expect(salmaMatch.adviceText).toContain("✅");
      expect(salmaMatch.reason).toContain("même ville");
      expect(salmaMatch.reason).toContain("budget proche");
      expect(salmaMatch.reason).toContain("même lifestyle");
    }
  });

  test("Should handle budget with DT suffix (e.g., '2 DT')", async () => {
    // Override the mock to test budget parsing with "DT" suffix
    global.strapi.db.query.mockImplementation((uid) => {
      if (uid === "plugin::users-permissions.user") {
        return {
          findOne: jest.fn().mockResolvedValue({
            id: currentUserId,
            username: "current-user",
          }),
        };
      }

      if (uid === "api::etudiant.etudiant") {
        return {
          findOne: jest.fn((options) => {
            const where = options?.where;
            if (where?.user === currentUserId) {
              return Promise.resolve({
                id: 100,
                nom: "Current",
                prenom: "User",
                user: { id: currentUserId, username: "current-user" },
                address: "Jendouba",
                budget: "2 DT", // With DT suffix
                preferenceLifestyle: "calme",
                preferenceSmoker: false,
                preferenceGender: "female",
                preferences: "Femme uniquement, non fumeur",
              });
            }
            return Promise.resolve(null);
          }),
        };
      }

      if (uid === "api::colocation-post.colocation-post") {
        return {
          findOne: jest.fn().mockResolvedValue(null),
          findMany: jest.fn().mockResolvedValue([
            {
              id: 201,
              user: { id: 2, username: "candidate" },
              student: {
                prenom: "Test",
                nom: "Candidate",
                gender: "female",
                address: "Jendouba",
                budget: "2 DT", // With DT suffix
                preferenceLifestyle: "calme",
                preferenceSmoker: false,
                preferenceGender: "female",
              },
              city: "Jendouba",
              budget: "2 DT",
              logementType: "chambre",
              preferenceLifestyle: "calme",
              preferenceSmoker: false,
              preferenceGender: "female",
              status: "active",
            },
          ]),
        };
      }

      if (uid === "api::review.review") {
        return {
          findMany: jest.fn().mockResolvedValue([]),
        };
      }

      return { findOne: jest.fn().mockResolvedValue(null) };
    });

    const result = await colocationService.matchColocation(currentUserId);
    const matches = result.matches;

    expect(matches.length).toBeGreaterThan(0);
    const testMatch = matches[0];
    // Should handle "2 DT" budget correctly
    expect(testMatch.score).toBeGreaterThan(50);
  });
});
