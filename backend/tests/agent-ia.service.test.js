jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

const agentIAService = require("../src/api/agent-ia/services/agent-ia");

describe("agentIAService", () => {
  beforeEach(() => {
    process.env.GEMINI_API_KEY = "";

    global.strapi = {
      log: {
        error: jest.fn(),
        warn: jest.fn(),
        info: jest.fn(),
      },
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::etudiant.etudiant") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where?.user === 1) {
                  return {
                    id: 10,
                    nom: "Doe",
                    prenom: "Jane",
                    user: { id: 1, username: "jane", email: "jane@example.com" },
                    budget: 700,
                    address: "Tunis",
                    gender: "female",
                    smoking: false,
                    pets: false,
                    cleanliness: "high",
                    duration: "6_months",
                    preferences: JSON.stringify({
                      preferredGender: "female",
                    }),
                  };
                }

                if (where?.id === 20) {
                  return {
                    id: 20,
                    nom: "Amy",
                    prenom: "Smith",
                    user: { id: 2, username: "amy", email: "amy@example.com" },
                    gender: "female",
                    smoking: false,
                    pets: false,
                    cleanliness: "high",
                    duration: "6_months",
                  };
                }

                return null;
              }),
              findMany: jest.fn(({ where }) => {
                if (where?.id?.$ne === 10) {
                  return [
                    {
                      id: 20,
                      nom: "Amy",
                      prenom: "Smith",
                      user: { id: 2, username: "amy", email: "amy@example.com" },
                      gender: "female",
                      smoking: false,
                      pets: false,
                      cleanliness: "high",
                      duration: "6_months",
                    },
                  ];
                }

                return [];
              }),
            };
          }

          if (uid === "api::logement.logement") {
            return {
              findMany: jest.fn().mockResolvedValue([]),
              findOne: jest.fn(({ where }) => {
                if (where?.id === 50) {
                  return {
                    id: 50,
                    title: "Studio centre ville",
                    price: 650,
                    owner: { id: 5, user: { id: 7 } },
                  };
                }
                return null;
              }),
            };
          }

          if (uid === "api::review.review") {
            return {
              findMany: jest.fn(({ where }) => {
                if (where?.logement?.owner === 5) {
                  return [
                    {
                      id: 301,
                      rating: 4,
                      comment: "Très bon logement",
                      createdAt: "2026-04-15T10:00:00.000Z",
                      logement: { id: 50 },
                      etudiant: { id: 10 },
                    },
                  ];
                }

                return [];
              }),
            };
          }

          return {
            findOne: jest.fn().mockResolvedValue(null),
            findMany: jest.fn().mockResolvedValue([]),
          };
        }),
      },
    };
  });

  afterEach(() => {
    delete process.env.GEMINI_API_KEY;
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("matching uses student schema fields for compatibility filtering", async () => {
    const result = await agentIAService.matching({ id: 1 });

    expect(global.strapi.db.query).toHaveBeenCalledWith("api::etudiant.etudiant");
    expect(result.data.candidates).toHaveLength(1);
    expect(result.data.candidates[0]).toMatchObject({
      id: 20,
      gender: "female",
      smoking: false,
      pets: false,
      cleanliness: "high",
      duration: "6_months",
    });
    expect(result.data.summary).toContain("Gemini n'est pas configuré");
  });

  test("analyzeReviews filters owner reviews through logement owner relation", async () => {
    const result = await agentIAService.analyzeReviews(
      { id: 1 },
      { ownerId: 5 }
    );

    expect(global.strapi.db.query).toHaveBeenCalledWith("api::review.review");
    expect(result.data.reviews).toEqual([
      expect.objectContaining({
        id: 301,
        rating: 4,
        logementId: 50,
        studentId: 10,
      }),
    ]);
    expect(result.data.summary).toContain("Gemini n'est pas configuré");
  });
});
