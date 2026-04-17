const conversationService = require("../src/api/conversation/services/conversation");

describe("conversationService", () => {
  beforeEach(() => {
    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::logement.logement") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.id === 1) {
                  return { id: 1, owner: { user: { id: 5 } } };
                }
                return null;
              }),
            };
          }
          if (uid === "api::conversation.conversation") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.id === 100) {
                  return { id: 100, student: { id: 2 }, owner: { id: 5 } };
                }
                return null;
              }),
            };
          }
          if (uid === "api::message.message") {
            return {
              findMany: jest.fn().mockResolvedValue([]),
              findOne: jest.fn().mockResolvedValue({ id: 200, text: "hello" }),
            };
          }
          if (uid === "api::etudiant.etudiant") {
            return { findOne: jest.fn().mockResolvedValue({ id: 2, user: 2 }) };
          }
          if (uid === "api::owner.owner") {
            return { findOne: jest.fn().mockResolvedValue(null) };
          }
          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      entityService: {
        create: jest.fn().mockResolvedValue({ id: 101, student: 2, owner: 5, logement: 1 }),
      },
      plugin: jest.fn().mockReturnValue({ service: jest.fn().mockReturnValue({ upload: jest.fn().mockResolvedValue({}) }) }),
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("createOrGet rejects missing logementId", async () => {
    await expect(conversationService.createOrGet({ id: 2 }, {})).rejects.toThrow(
      "logementId requis"
    );
  });

  test("createOrGet rejects invalid logement", async () => {
    await expect(conversationService.createOrGet({ id: 2 }, { logementId: 999 })).rejects.toThrow(
      "Logement introuvable"
    );
  });

  test("sendMessage rejects empty message and non-owner/non-student access", async () => {
    await expect(conversationService.sendMessage({ id: 999 }, 100, {})).rejects.toThrow(
      "Accès refusé à cette conversation"
    );
  });

  test("getMessages rejects unauthorized access to conversation", async () => {
    await expect(conversationService.getMessages({ id: 999 }, 100)).rejects.toThrow(
      "Accès refusé à cette conversation"
    );
  });
});
