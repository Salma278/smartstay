jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

jest.mock("../src/api/colocation/services/colocation", () => ({
  matchColocation: jest.fn().mockResolvedValue({ matches: [] }),
}));

describe("urgent assistant routing fixes", () => {
  const logementFindMock = jest.fn();
  let service;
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
      service: jest.fn((uid) => (uid === "api::logement.logement" ? { find: logementFindMock } : null)),
      log: { info: jest.fn(), warn: jest.fn(), error: jest.fn() },
    };
    service = require("../src/api/agent-ia/services/agent-ia");
    internals = service.__internals;
  });

  afterEach(() => {
    delete global.strapi;
    jest.resetAllMocks();
  });

  test("1 override French respected and cleaned", async () => {
    logementFindMock.mockResolvedValue({ data: [{ id: 1, title: "L1", city: "Kef", amenities: ["Parking"], price: 350 }], meta: {} });
    const a = internals.analyzeAssistantMessage("jwbni en français nheb logement feha parking", {});
    expect(a.responseStyle).toBe("french");
    expect(a.cleanedMessage).toBe("nheb logement feha parking");
    expect(a.intent).toBe("logement");
    const r = await service.chat({ id: 7 }, { message: "jwbni en français nheb logement feha parking" });
    expect(r.reply).toContain("J’ai compris");
  });

  test("override persists for next message in session", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 30, title: "Kef Wifi", city: "Kef", amenities: ["WIFI"], price: 300 }],
      meta: {},
    });
    const first = await service.chat({ id: 7 }, { message: "jwbni en français nheb logement feha parking" });
    expect(first.data.responseStyle).toBe("french");
    const second = await service.chat({ id: 7 }, { message: "nheb logement feha wifi" });
    expect(second.data.responseStyle).toBe("french");
    expect(second.reply).toMatch(/J’ai compris|Je cherche/i);
  });

  test("2 tunisian latin style", async () => {
    logementFindMock.mockResolvedValue({ data: [{ id: 2, title: "L2", city: "Kef", amenities: ["WIFI"], price: 300 }], meta: {} });
    const r = await service.chat({ id: 7 }, { message: "nheb logement feha wifi" });
    expect(r.data.responseStyle).toBe("tunisian_latin");
  });

  test("3 ta9s outOfScope no search", async () => {
    const a = internals.analyzeAssistantMessage("ta9s fi jendouba", {});
    expect(a.intent).toBe("outOfScope");
    expect(a.shouldSearch).toBe(false);
    const r = await service.chat({ id: 7 }, { message: "ta9s fi jendouba" });
    expect(r.intent).toBe("OUT_OF_SCOPE");
    expect(logementFindMock).not.toHaveBeenCalled();
  });

  test("4 city alone vague", async () => {
    const a = internals.analyzeAssistantMessage("jendouba", {});
    expect(a.intent).toBe("vague");
    expect(a.shouldSearch).toBe(false);
  });

  test("5 logement fi kef parking triggers search", async () => {
    logementFindMock.mockResolvedValue({ data: [{ id: 5, title: "L5", city: "Kef", amenities: ["Parking"], price: 320 }], meta: {} });
    const a = internals.analyzeAssistantMessage("logement fi kef w feha parking", {});
    expect(a.intent).toBe("logement");
    expect(a.city).toMatch(/Kef/i);
    expect(a.filters).toContain("Parking");
  });

  test("6 3lech follow-up with context => decisionAdvice", async () => {
    const a = internals.analyzeAssistantMessage("3lech?", { lastLogementResults: [{ id: 1 }] });
    expect(a.intent).toBe("decisionAdvice");
    expect(a.isFollowUp).toBe(true);
  });

  test("7 anehi 5ir follow-up with context => decisionAdvice", async () => {
    const a = internals.analyzeAssistantMessage("anehi 5ir?", { lastLogementResults: [{ id: 1 }, { id: 2 }] });
    expect(a.intent).toBe("decisionAdvice");
  });

  test("8 bech tansa7ni context => decisionAdvice", async () => {
    const a = internals.analyzeAssistantMessage("bech tansa7ni?", { lastLogementResults: [{ id: 1 }] });
    expect(a.intent).toBe("decisionAdvice");
    expect(a.responseStyle).toBe("tunisian_latin");
  });

  test("9 ktibli owner => tunisian latin owner message", async () => {
    const r = await service.chat({ id: 7 }, { message: "ktibli message lel owner" });
    expect(r.effectiveIntent).toBe("MESSAGE_WRITING");
    expect(r.data.responseStyle).toBe("tunisian_latin");
  });

  test("10 donne moi message proprietaire => french", async () => {
    const r = await service.chat({ id: 7 }, { message: "donne moi message pour propriétaire" });
    expect(r.data.responseStyle).toBe("french");
  });

  test("11 message lel binome => tunisian latin", async () => {
    const r = await service.chat({ id: 7 }, { message: "message lel binome" });
    expect(r.data.responseStyle).toBe("tunisian_latin");
  });

  test("12 arabic owner message", async () => {
    const r = await service.chat({ id: 7 }, { message: "اكتبلي رسالة لصاحب الدار" });
    expect(r.data.responseStyle).toBe("tunisian_arabic");
    expect(r.effectiveIntent).toBe("MESSAGE_WRITING");
  });
});
