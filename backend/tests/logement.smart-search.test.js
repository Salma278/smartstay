const logementService = require("../src/api/logement/services/logement");

describe("logementService.find smart search", () => {
  const logements = [
    {
      id: 1,
      title: "Studio à Jendouba",
      city: "Jendouba",
      location: "Jendouba centre",
      address: "Jendouba",
      details: "studio",
      price: 250,
      rooms: 1,
      amenities: ["wifi", "transport", "calme"],
      houseRules: ["Non fumeur", "Heures calmes"],
      isFurnished: true,
      campusDistanceKm: 1.2,
      reviews: [{ rating: 5 }, { rating: 4 }],
      createdAt: "2026-04-25T10:00:00.000Z",
    },
    {
      id: 2,
      title: "Chambre Kef",
      city: "Kef",
      location: "Kef",
      address: "Kef",
      details: "chambre",
      price: 180,
      rooms: 1,
      amenities: ["wifi"],
      houseRules: [],
      isFurnished: false,
      campusDistanceKm: 3.5,
      reviews: [{ rating: 3 }],
      createdAt: "2026-04-26T10:00:00.000Z",
    },
    {
      id: 3,
      title: "Appartement Tunis",
      city: "Tunis",
      location: "Tunis",
      address: "Tunis",
      details: "appartement",
      price: 600,
      rooms: 3,
      amenities: ["transport"],
      houseRules: ["Pas d'animaux"],
      isFurnished: true,
      campusDistanceKm: 2.0,
      reviews: [],
      createdAt: "2026-04-27T10:00:00.000Z",
    },
  ];

  beforeEach(() => {
    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid !== "api::logement.logement") {
            return {
              count: jest.fn().mockResolvedValue(0),
              findMany: jest.fn().mockResolvedValue([]),
            };
          }

          return {
            count: jest.fn().mockImplementation(async ({ where }) => {
              const cityFilter = JSON.stringify(where || {}).toLowerCase();
              if (cityFilter.includes("jendouba")) return 1;
              if (cityFilter.includes("kef")) return 1;
              if (cityFilter.includes("sidi bouzid")) return 0;
              return logements.length;
            }),
            findMany: jest.fn().mockImplementation(async ({ where }) => {
              const whereText = JSON.stringify(where || {}).toLowerCase();
              if (whereText.includes("jendouba")) {
                return logements.filter((l) => l.city.toLowerCase() === "jendouba");
              }
              if (whereText.includes("kef")) {
                return logements.filter((l) => l.city.toLowerCase() === "kef");
              }
              if (whereText.includes("sidi bouzid")) {
                return [];
              }
              return logements;
            }),
          };
        }),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("studio fi jendouba moins de 300dt", async () => {
    const result = await logementService.find({
      location: "Jendouba",
      details: "studio",
      maxPrice: 300,
      sortBy: "relevance",
    });
    expect(result.data.length).toBeGreaterThan(0);
    expect(result.data.every((l) => String(l.city).toLowerCase().includes("jendouba"))).toBe(true);
    expect(result.data[0].relevanceScore).toBeGreaterThan(0);
    expect(String(result.data[0].shortReason || "")).not.toContain("NaN");
  });

  test("chambre proche université avec wifi", async () => {
    const result = await logementService.find({
      details: "chambre",
      wifi: "true",
      nearUniversity: "true",
      sortBy: "relevance",
    });
    expect(result.data.length).toBeGreaterThan(0);
    expect(result.data[0]).toHaveProperty("relevanceScore");
    expect(result.data[0]).toHaveProperty("shortReason");
  });

  test("logement moins cher fi kef", async () => {
    const result = await logementService.find({
      location: "Kef",
      sortBy: "moins_cher",
    });
    expect(result.data.length).toBeGreaterThan(0);
    expect(result.data[0].city).toBe("Kef");
  });

  test("city specified with no matches should not return other cities", async () => {
    const result = await logementService.find({
      location: "Sidi Bouzid",
      sortBy: "relevance",
    });
    expect(result.data).toEqual([]);
  });

  test("relevance score is numeric and no NaN in reason", async () => {
    const result = await logementService.find({
      location: "Jendouba",
      maxPrice: 300,
      details: "studio",
      wifi: "true",
      furnished: "true",
      sortBy: "relevance",
    });
    expect(result.data.length).toBeGreaterThan(0);
    for (const item of result.data) {
      expect(Number.isFinite(Number(item.relevanceScore))).toBe(true);
      expect(String(item.shortReason || "")).not.toContain("NaN");
    }
  });

  test("filters by real houseRules options", async () => {
    const result = await logementService.find({
      houseRules: "Non fumeur,Heures calmes",
      sortBy: "relevance",
    });
    expect(result.data.length).toBeGreaterThan(0);
    expect(result.data.every((l) => Array.isArray(l.houseRules))).toBe(true);
    expect(
      result.data.every((l) => l.houseRules.includes("Non fumeur") && l.houseRules.includes("Heures calmes"))
    ).toBe(true);
  });
});
