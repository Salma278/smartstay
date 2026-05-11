jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

jest.mock("../src/api/colocation/services/colocation", () => ({
  matchColocation: jest.fn().mockResolvedValue({ matches: [] }),
}));

describe("agentIAService decisionAdvice + messageWriting intents", () => {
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

  test("3lech after logement results => decisionAdvice", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 1, title: "Studio A", city: "Kef", price: 450, matchedFilters: ["WIFI"] }],
      meta: {},
    });
    await agentIAService.chat({ id: 7 }, { message: "nheb logement feha wifi" });
    const result = await agentIAService.chat({ id: 7 }, { message: "3lech" });
    expect(result.effectiveIntent).toBe("DECISION_ADVICE");
    expect(result.reply).toContain("7asb les données eli mawjoudin");
  });

  test("anehi 5ir after multiple results => brief compare", async () => {
    logementFindMock.mockResolvedValue({
      data: [
        { id: 1, title: "Studio Top", city: "Kef", price: 430, globalScore: 88, matchedFilters: ["WIFI", "Parking"] },
        { id: 2, title: "Studio B", city: "Kef", price: 410, globalScore: 70, matchedFilters: ["WIFI"] },
      ],
      meta: {},
    });
    await agentIAService.chat({ id: 7 }, { message: "logement fi kef w feha wifi" });
    const result = await agentIAService.chat({ id: 7 }, { message: "anehi 5ir" });
    expect(result.effectiveIntent).toBe("DECISION_ADVICE");
    expect(result.reply).toContain("1er choix");
  });

  test("bech tansa7ni after result => advice, not fallback", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 3, title: "Studio C", city: "Tunis", price: 500, missingFilters: ["Climatisation"] }],
      meta: {},
    });
    await agentIAService.chat({ id: 7 }, { message: "nheb logement feha parking" });
    const result = await agentIAService.chat({ id: 7 }, { message: "bech tansa7ni" });
    expect(result.effectiveIntent).toBe("DECISION_ADVICE");
    expect(result.reply).toContain("7asb les données eli mawjoudin");
  });

  test("pourquoi ce choix => French advice", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 4, title: "Appart D", city: "Sfax", price: 620, filterMatchScore: 76 }],
      meta: {},
    });
    await agentIAService.chat({ id: 7 }, { message: "je veux logement avec wifi" });
    const result = await agentIAService.chat({ id: 7 }, { message: "pourquoi ce choix" });
    expect(result.effectiveIntent).toBe("DECISION_ADVICE");
    expect(result.data.responseStyle).toBe("french");
    expect(result.reply).toContain("Selon les informations visibles");
  });

  test("شنوة رايك => Arabic advice", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 5, title: "Dar E", city: "Jendouba", price: 380, globalScore: 82 }],
      meta: {},
    });
    await agentIAService.chat({ id: 7 }, { message: "نحب دار فيها parking" });
    const result = await agentIAService.chat({ id: 7 }, { message: "شنوة رايك" });
    expect(result.effectiveIntent).toBe("DECISION_ADVICE");
    expect(result.data.responseStyle).toBe("tunisian_arabic");
    expect(result.reply).toContain("حسب المعلومات المتوفرة");
  });

  test("no context + 3lech => asks focused context", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "3lech" });
    expect(result.effectiveIntent).toBe("DECISION_ADVICE");
    expect(result.reply).toContain("ab3athli logement wala binome");
  });

  test("ktibli message lel owner => owner message Tunisian Latin", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "ktibli message lel owner" });
    expect(result.effectiveIntent).toBe("MESSAGE_WRITING");
    expect(result.data.responseStyle).toBe("tunisian_latin");
    expect(result.reply).toMatch(/int[eé]ress[eé]\(e\) bel logement/i);
  });

  test("donne moi message pour propriétaire => owner message French", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "donne moi message pour propriétaire" });
    expect(result.effectiveIntent).toBe("MESSAGE_WRITING");
    expect(result.data.responseStyle).toBe("french");
    expect(result.reply).toContain("Bonjour, je suis intéressé(e) par votre logement");
  });

  test("اكتبلي رسالة لصاحب الدار => owner message Arabic", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "اكتبلي رسالة لصاحب الدار" });
    expect(result.effectiveIntent).toBe("MESSAGE_WRITING");
    expect(result.data.responseStyle).toBe("tunisian_arabic");
    expect(result.reply).toContain("أنا مهتم/ة بالlogement");
  });

  test("message lel binome => binome message", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "message lel binome" });
    expect(result.effectiveIntent).toBe("MESSAGE_WRITING");
    expect(result.reply).toMatch(/bin[oô]me/i);
  });

  test("explicit override applies to message writing", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "jwbni en français ktibli message lel owner" });
    expect(result.effectiveIntent).toBe("MESSAGE_WRITING");
    expect(result.data.responseStyle).toBe("french");
    expect(result.reply).toContain("Bonjour, je suis intéressé(e) par votre logement");
  });

  test("advice uses visible data and does not claim absolute trust", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 9, title: "Studio Trust", city: "Kef", price: 420, globalScore: 83 }],
      meta: {},
    });
    await agentIAService.chat({ id: 7 }, { message: "logement fi kef" });
    const result = await agentIAService.chat({ id: 7 }, { message: "chnowa rayek" });
    expect(result.reply).not.toMatch(/100% trusted|fiable a 100%|مضمون 100%/i);
  });
});
