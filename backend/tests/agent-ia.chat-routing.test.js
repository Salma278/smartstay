jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

jest.mock("../src/api/colocation/services/colocation", () => ({
  matchColocation: jest.fn(),
}));

const colocationService = require("../src/api/colocation/services/colocation");
const agentIAService = require("../src/api/agent-ia/services/agent-ia");

describe("agentIAService.chat routing", () => {
  const logementFindMock = jest.fn();

  beforeEach(() => {
    logementFindMock.mockReset();
    colocationService.matchColocation.mockReset();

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
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("routes logement intent to logement service only", async () => {
    logementFindMock.mockResolvedValue({
      data: [{ id: 1, title: "Studio centre" }],
      meta: {},
    });

    const result = await agentIAService.chat(
      { id: 7 },
      { message: "Je cherche un studio logement pas cher" }
    );

    expect(logementFindMock).toHaveBeenCalledTimes(1);
    expect(colocationService.matchColocation).not.toHaveBeenCalled();
    expect(result.data).toEqual(
      expect.objectContaining({
        answer: expect.any(String),
        intent: "SEARCH_LOGEMENT",
      })
    );
    expect(result.logements).toEqual(expect.any(Array));
  });

  test("routes colocation intent to matchColocation only", async () => {
    colocationService.matchColocation.mockResolvedValue([
      { userId: 12, name: "Ahmed", score: 90 },
    ]);

    const result = await agentIAService.chat(
      { id: 7 },
      { message: "Trouve une colocation compatible pour moi" }
    );

    expect(colocationService.matchColocation).toHaveBeenCalledWith(7);
    expect(logementFindMock).not.toHaveBeenCalled();
    expect(result.data).toEqual(
      expect.objectContaining({
        answer: expect.any(String),
        intent: "MATCH_COLOCATION",
      })
    );
    expect(result.matches).toEqual(expect.any(Array));
  });

  test("routes unknown message to general response", async () => {
    const result = await agentIAService.chat({ id: 7 }, { message: "Salut, aide moi" });

    expect(logementFindMock).not.toHaveBeenCalled();
    expect(colocationService.matchColocation).not.toHaveBeenCalled();
    expect(result.data).toEqual(
      expect.objectContaining({
        answer: expect.any(String),
        intent: "GENERAL",
      })
    );
    expect(result.reply).toEqual(expect.any(String));
  });
});
