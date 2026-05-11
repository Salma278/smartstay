jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

describe("agentIAService conversation flow", () => {
  const user = { id: 7 };
  const logementFind = jest.fn();
  const matchColocation = jest.fn();

  beforeEach(() => {
    jest.resetModules();
    delete process.env.GOOGLE_API_KEY;
    logementFind.mockReset();
    matchColocation.mockReset();

    jest.doMock("../src/api/colocation/services/colocation", () => ({
      matchColocation,
    }));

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
          return { find: logementFind };
        }
        return null;
      }),
      log: {
        info: jest.fn(),
        warn: jest.fn(),
        error: jest.fn(),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
    delete process.env.GOOGLE_API_KEY;
  });

  test("after choice question, short confirmation asks clarification", async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    const first = await agentIAService.chat(user, {
      message: "je veux ton aide",
    });
    expect(first.intent).toBe("GENERAL");

    const second = await agentIAService.chat(user, {
      message: "cv",
    });
    expect(second.reply.toLowerCase()).toContain("tu veux");
    expect(second.intent).toBe("GENERAL_CONFIRMATION");
  });

  test("after choice question, 'logement' triggers logement flow", async () => {
    logementFind.mockResolvedValue({ data: [{ id: 1, title: "Studio" }], meta: {} });
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    await agentIAService.chat(user, { message: "ok" });
    const result = await agentIAService.chat(user, { message: "logement" });

    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
  });

  test("after choice question, 'coloc' triggers colocation flow", async () => {
    matchColocation.mockResolvedValue({
      matches: [
        {
          user: { id: 2 },
          score: 90,
          reason: "ok",
          confidenceStatus: "high",
          confidenceLabel: "🔥 Confiance élevée",
        },
      ],
    });
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    await agentIAService.chat(user, { message: "hello" });
    const result = await agentIAService.chat(user, { message: "coloc" });

    expect(result.intent).toBe("MATCH_COLOCATION");
    expect(matchColocation).toHaveBeenCalledWith(7);
    expect(result.reply).toContain("أفضل match ليك هو");
    expect(result.reply).toContain("score عالي برشة");
    expect(result.reply).toContain("🔥 Confiance élevée");
    expect(result.reply).toContain("تحب نعاونك تبعث message ولا نشوفولك matches آخرين؟");
  });

  test("draft message includes score and short reason", async () => {
    const remembered = [
      {
        user: { id: 2, name: "Salma" },
        score: 70,
        reason: "Même ville, budget proche",
        positiveFactors: [{ label: "Même ville (Jendouba)" }],
      },
    ];
    matchColocation.mockResolvedValue({ matches: remembered });
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    await agentIAService.chat(user, { message: "coloc" });
    const draft = await agentIAService.chat(user, { message: "ektebli message casual" });

    expect(draft.intent).toBe("AFTER_MATCH_DRAFT_MESSAGE");
    expect(draft.reply).toContain("70%");
    expect(draft.reply.toLowerCase()).toContain("jendouba");
  });

  test("decision answer changes by score thresholds", async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    matchColocation.mockResolvedValue({ matches: [{ user: { id: 1, name: "A" }, score: 85 }] });
    await agentIAService.chat(user, { message: "coloc" });
    const high = await agentIAService.chat(user, { message: "tnas7ni ncoloci m3ah?" });
    expect(high.reply).toContain("Oui ✅");

    matchColocation.mockResolvedValue({ matches: [{ user: { id: 1, name: "A" }, score: 70 }] });
    await agentIAService.chat(user, { message: "coloc" });
    const medium = await agentIAService.chat(user, { message: "tnas7ni ncoloci m3ah?" });
    expect(medium.reply).toContain("بحذر");

    matchColocation.mockResolvedValue({ matches: [{ user: { id: 1, name: "A" }, score: 50 }] });
    await agentIAService.chat(user, { message: "coloc" });
    const low = await agentIAService.chat(user, { message: "tnas7ni ncoloci m3ah?" });
    expect(low.reply).toContain("Non ❌");
  });

  test("after choice question, rejection asks again differently", async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    await agentIAService.chat(user, { message: "je veux ton aide" });
    const result = await agentIAService.chat(user, { message: "no" });

    expect(result.intent).toBe("GENERAL_REJECTION");
    expect(result.reply.toLowerCase()).toContain("logement");
    expect(result.reply.toLowerCase()).toContain("coloc");
  });

  test("after match found, short confirmation returns remembered matches without rerouting", async () => {
    const remembered = [{ user: { id: 2, name: "Ahmed" }, score: 85, reason: "budget + city" }];
    matchColocation.mockResolvedValue({ matches: remembered });
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    const first = await agentIAService.chat(user, { message: "coloc" });
    expect(first.intent).toBe("MATCH_COLOCATION");
    expect(first.matches).toHaveLength(1);
    expect(first.matches[0]).toEqual(
      expect.objectContaining({
        userId: 2,
        name: "Ahmed",
        score: 85,
        reason: "budget + city",
      })
    );

    const second = await agentIAService.chat(user, { message: "ok" });
    expect(second.intent).toBe("AFTER_MATCH_FOUND_SHOW");
    expect(second.matches).toHaveLength(1);
    expect(second.matches[0]).toEqual(
      expect.objectContaining({
        userId: 2,
        name: "Ahmed",
        score: 85,
        reason: "budget + city",
      })
    );
    expect(second.reply.toLowerCase()).toContain("profils");
    expect(matchColocation).toHaveBeenCalledTimes(1);
  });

  test("after match found, rejection asks what to adjust and keeps matches in response", async () => {
    const remembered = [{ user: { id: 5, name: "Sarra" }, score: 72, reason: "meme ville" }];
    matchColocation.mockResolvedValue({ matches: remembered });
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    await agentIAService.chat(user, { message: "colocation" });
    const second = await agentIAService.chat(user, { message: "non" });

    expect(second.intent).toBe("AFTER_MATCH_FOUND_REJECT");
    expect(second.matches).toHaveLength(1);
    expect(second.matches[0]).toEqual(
      expect.objectContaining({
        userId: 5,
        name: "Sarra",
        score: 72,
        reason: "meme ville",
      })
    );
    expect(second.reply.toLowerCase()).toContain("budget");
    expect(second.reply.toLowerCase()).toContain("lifestyle");
    expect(matchColocation).toHaveBeenCalledTimes(1);
  });
});
