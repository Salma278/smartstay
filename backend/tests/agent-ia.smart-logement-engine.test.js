jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

jest.mock("../src/api/colocation/services/colocation", () => ({
  matchColocation: jest.fn().mockResolvedValue({ matches: [] }),
}));

describe("agentIA smart logement engine", () => {
  const logementFindMock = jest.fn();
  let agentIAService;
  let internals;

  beforeEach(() => {
    jest.resetModules();
    logementFindMock.mockReset();

    global.strapi = {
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
        if (uid === "api::logement.logement") return { find: logementFindMock };
        return null;
      }),
      log: { info: jest.fn(), warn: jest.fn(), error: jest.fn() },
    };

    agentIAService = require("../src/api/agent-ia/services/agent-ia");
    internals = agentIAService.__internals;
  });

  afterEach(() => {
    delete global.strapi;
    jest.resetAllMocks();
  });

  test("extracts studio+kef+budget+wifi+clim", () => {
    const c = internals.extractAdvancedCriteria("nheb studio fi kef b 400dt feha wifi w clim", "tunisian_latin");
    expect(c.logementType).toBe("studio");
    expect(c.city).toMatch(/Kef/i);
    expect(c.budgetMax).toBe(400);
    expect(c.filters).toEqual(expect.arrayContaining(["WIFI", "Climatisation"]));
  });

  test("extracts French appartement query", () => {
    const c = internals.extractAdvancedCriteria(
      "je cherche appartement à Jendouba moins de 500 avec parking",
      "french"
    );
    expect(c.city).toMatch(/Jendouba/i);
    expect(c.budgetMax).toBe(500);
    expect(c.logementType).toBe("appartement");
    expect(c.filters).toContain("Parking");
  });

  test("extracts proximity fac + 2km", () => {
    const c = internals.extractAdvancedCriteria("nheb logement proche fac max 2km", "tunisian_latin");
    expect(c.proximityTarget).toBe("university");
    expect(c.maxDistanceKm).toBe(2);
  });

  test("negative wording bla wifi turns into required WIFI", () => {
    const c = internals.extractAdvancedCriteria("ma nhebch logement bla wifi", "tunisian_latin");
    expect(c.filters).toContain("WIFI");
  });

  test("parking alone is vague and should not trigger direct search", async () => {
    const c = internals.extractAdvancedCriteria("parking", "tunisian_latin");
    expect(c.intent).toBe("vague");

    const result = await agentIAService.chat({ id: 7 }, { message: "parking" });
    expect(["GENERAL", "UNKNOWN"]).toContain(result.effectiveIntent);
    expect(result.reply).toMatch(/ville|budget|WIFI|Parking|Climatisation/i);
    expect(logementFindMock).not.toHaveBeenCalled();
  });

  test("weather ta9s is outOfScope", async () => {
    const c = internals.extractAdvancedCriteria("ta9s fi jendouba", "tunisian_latin");
    expect(c.intent).toBe("outOfScope");
    const result = await agentIAService.chat({ id: 7 }, { message: "ta9s fi jendouba" });
    expect(result.intent).toBe("OUT_OF_SCOPE");
    expect(logementFindMock).not.toHaveBeenCalled();
  });

  test("ranking exact first and globalScore metadata exists", () => {
    const criteria = {
      city: "Kef",
      budgetMax: 400,
      logementType: "studio",
      filters: ["WIFI", "Parking"],
      houseRules: [],
      excludedFilters: [],
    };
    const ranked = internals.scoreAndRankLogements(
      [
        { id: 1, title: "A", city: "Kef", details: "studio", price: 390, amenities: ["WIFI", "Parking"], rating: 4.5, availableNow: true },
        { id: 2, title: "B", city: "Kef", details: "studio", price: 430, amenities: ["WIFI"], rating: 4.8, availableNow: true },
        { id: 3, title: "C", city: "Sfax", details: "studio", price: 380, amenities: ["Parking"], rating: 4.0, availableNow: false },
      ],
      criteria
    );
    expect(ranked[0].id).toBe(1);
    expect(ranked[0]).toEqual(expect.objectContaining({ globalScore: expect.any(Number), filterMatchScore: expect.any(Number) }));
    expect(ranked[1].missingCriteria).toContain("Budget dépassé");
  });

  test("budget over max gets penalty + missingCriteria", () => {
    const ranked = internals.scoreAndRankLogements(
      [{ id: 8, city: "Kef", details: "studio", price: 520, amenities: ["WIFI"], rating: 4.2 }],
      { city: "Kef", budgetMax: 400, logementType: "studio", filters: ["WIFI"], houseRules: [] }
    );
    expect(ranked[0].budgetMatchScore).toBeLessThan(100);
    expect(ranked[0].missingCriteria).toContain("Budget dépassé");
  });

  test("explicit city does not leak unrelated cities when searching", async () => {
    logementFindMock.mockResolvedValue({
      data: [
        { id: 21, title: "Redeyef House", city: "Redeyef", details: "studio", price: 300, amenities: ["Parking"] },
        { id: 22, title: "Kef House", city: "Kef", details: "studio", price: 340, amenities: [] },
      ],
      meta: {},
    });
    const result = await agentIAService.chat({ id: 7 }, { message: "logement fi kef w feha parking" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(Array.isArray(result.logements)).toBe(true);
    expect(result.logements.every((x) => String(x.city || x.location || "").toLowerCase().includes("kef"))).toBe(true);
  });

  test("French query keeps French response and override still works", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 11, title: "Studio", city: "Kef", details: "studio", price: 390, amenities: ["WIFI"] }],
      meta: {},
    });
    const fr = await agentIAService.chat({ id: 7 }, { message: "je cherche logement avec wifi à kef" });
    expect(fr.data.responseStyle).toBe("french");
    const override = await agentIAService.chat({ id: 7 }, { message: "jwbni en français nheb logement feha wifi" });
    expect(override.data.responseStyle).toBe("french");
  });
});
