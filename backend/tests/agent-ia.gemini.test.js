jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

describe("agentIAService Gemini integration", () => {
  let getGenerativeModelMock;
  let generateContentMock;
  let GoogleGenerativeAIMock;

  beforeEach(() => {
    jest.resetModules();
    process.env.GOOGLE_API_KEY = "test-google-key";

    generateContentMock = jest.fn().mockResolvedValue({
      response: {
        text: () => "Salem 👋 khir? Hedhi suggestions mrigla selon budget mte3ek. Nheb nzid n9arrab zone?",
      },
    });

    getGenerativeModelMock = jest.fn(() => ({
      generateContent: generateContentMock,
    }));

    GoogleGenerativeAIMock = jest.fn(() => ({
      getGenerativeModel: getGenerativeModelMock,
    }));

    jest.doMock(
      "@google/generative-ai",
      () => ({
        GoogleGenerativeAI: GoogleGenerativeAIMock,
      }),
      { virtual: true }
    );

    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::etudiant.etudiant") {
            return {
              findOne: jest.fn().mockResolvedValue({
                id: 10,
                user: { id: 7, username: "student7" },
                budget: 550,
                address: "Tunis",
                preferences: { lifestyle: "calme" },
              }),
            };
          }
          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      service: jest.fn(() => ({
        find: jest.fn().mockResolvedValue({
          data: [{ id: 1, title: "Studio centre", city: "Tunis", price: 500 }],
          meta: {},
        }),
      })),
      log: {
        info: jest.fn(),
        warn: jest.fn(),
        error: jest.fn(),
      },
    };
  });

  afterEach(() => {
    delete process.env.GOOGLE_API_KEY;
    delete global.strapi;
    jest.resetAllMocks();
  });

  test("calls Gemini model gemini-1.5-flash and returns dynamic reply", async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    const result = await agentIAService.chat(
      { id: 7 },
      { message: "Je cherche un studio logement a tunis budget 550" }
    );

    expect(GoogleGenerativeAIMock).toHaveBeenCalledWith("test-google-key");
    expect(getGenerativeModelMock).toHaveBeenCalledWith({ model: "gemini-1.5-flash" });
    expect(generateContentMock).toHaveBeenCalledTimes(1);

    expect(result).toEqual(
      expect.objectContaining({
        reply: expect.stringContaining("Salem"),
        logements: expect.any(Array),
        matches: expect.any(Array),
        intent: "SEARCH_LOGEMENT",
      })
    );
  });
});
