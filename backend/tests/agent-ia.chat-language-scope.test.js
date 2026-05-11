jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

jest.mock("../src/api/colocation/services/colocation", () => ({
  matchColocation: jest.fn().mockResolvedValue({ matches: [] }),
}));

describe("agentIAService chat language + scope", () => {
  const logementFindMock = jest.fn();
  let agentIAService;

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
                budget: 500,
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
          return { find: logementFindMock };
        }
        return null;
      }),
      log: {
        error: jest.fn(),
        warn: jest.fn(),
        info: jest.fn(),
      },
    };

    agentIAService = require("../src/api/agent-ia/services/agent-ia");
  });

  afterEach(() => {
    delete global.strapi;
    jest.resetAllMocks();
  });

  test("1) explicit French override is respected and parking filter appears", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 1, title: "Studio Centre", city: "Tunis", price: 500 }],
      meta: {},
    });

    const result = await agentIAService.chat({ id: 7 }, { message: "jwbni en français nheb logement feha parking" });

    expect(result.data.responseStyle).toBe("french");
    expect(result.data.cleanedMessage).toBe("nheb logement feha parking");
    expect(result.reply).toContain("J’ai compris");
    expect(result.reply).toContain("Parking");
    expect(logementFindMock).toHaveBeenCalledTimes(1);
  });

  test("2) tunisian latin auto-style for latin tunisian request", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 2, title: "Studio", city: "Kef", price: 450 }],
      meta: {},
    });

    const result = await agentIAService.chat({ id: 7 }, { message: "nheb logement feha wifi" });

    expect(result.data.responseStyle).toBe("tunisian_latin");
    expect(result.reply).toContain("Fhemtek");
    expect(result.reply).toContain("WIFI");
  });

  test("3) French auto-style for French request", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 3, title: "Appart", city: "Tunis", price: 650 }],
      meta: {},
    });

    const result = await agentIAService.chat({ id: 7 }, { message: "je veux logement avec wifi" });

    expect(result.data.responseStyle).toBe("french");
    expect(result.reply).toContain("J’ai compris");
    expect(result.reply).toContain("WIFI");
  });

  test("3b) French auto-style for 'je veux logement avec parking'", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 31, title: "Studio Parking", city: "Tunis", price: 620 }],
      meta: {},
    });

    const result = await agentIAService.chat({ id: 7 }, { message: "je veux logement avec parking" });

    expect(result.data.responseStyle).toBe("french");
    expect(result.reply).toContain("J’ai compris");
    expect(result.reply).toContain("Parking");
  });

  test("4) Arabic-script auto-style for Arabic-script request", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 4, title: "Dar", city: "Sfax", price: 550 }],
      meta: {},
    });

    const result = await agentIAService.chat({ id: 7 }, { message: "نحب دار فيها parking" });

    expect(result.data.responseStyle).toBe("tunisian_arabic");
    expect(result.reply).toContain("فهمتك");
    expect(result.reply).toContain("Parking");
  });

  test("5) weather request is out of scope and must not trigger logement search", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "ta9s fi jendouba" });

    expect(result.intent).toBe("OUT_OF_SCOPE");
    expect(result.reply).toContain("Ena spécialisé ken fi recherche logement étudiant w colocation");
    expect(logementFindMock).not.toHaveBeenCalled();
  });

  test("6) city-only message is vague clarification and must not search directly", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "jendouba" });

    expect(result.intent).toBe("UNKNOWN");
    expect(result.reply).toContain("Peux-tu préciser");
    expect(logementFindMock).not.toHaveBeenCalled();
  });

  test("7) housing intent with city + parking triggers logement search", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 7, title: "Logement Kef", city: "Kef", price: 380 }],
      meta: {},
    });

    const result = await agentIAService.chat({ id: 7 }, { message: "logement fi kef w feha parking" });

    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(result.data.responseStyle).toBe("tunisian_latin");
    expect(result.reply).toContain("Parking");
    expect(logementFindMock).toHaveBeenCalledTimes(1);
    expect(logementFindMock.mock.calls[0][0]).toEqual(expect.objectContaining({ location: "Kef" }));
  });

  test("8) explicit override without accent keeps French and cleans message", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 8, title: "Logement Tunis", city: "Tunis", price: 420 }],
      meta: {},
    });

    const result = await agentIAService.chat(
      { id: 7 },
      { message: "jwbni en francais nheb logement feha parking" }
    );

    expect(result.data.responseStyle).toBe("french");
    expect(result.data.cleanedMessage).toBe("nheb logement feha parking");
    expect(result.reply).toContain("J’ai compris");
    expect(result.reply).toContain("Parking");
  });
});
