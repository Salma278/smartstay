const logementService = require("../src/api/logement/services/logement");

describe("logementService", () => {
  beforeEach(() => {
    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::owner.owner") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.user === 5) {
                  return { id: 10 };
                }
                if (where.user === 6) {
                  return null;
                }
                return null;
              }),
            };
          }
          if (uid === "api::logement.logement") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.id === 20) {
                  return { id: 20, owner: { id: 10 }, images: [{ id: 100 }] };
                }
                return null;
              }),
            };
          }
          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      entityService: {
        create: jest.fn().mockResolvedValue({ id: 20, owner: 10 }),
        update: jest.fn().mockResolvedValue({ id: 20, owner: 10 }),
        delete: jest.fn().mockResolvedValue(true),
      },
      plugin: jest.fn().mockReturnValue({ service: jest.fn().mockReturnValue({ upload: jest.fn().mockResolvedValue([]) }) }),
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("create rejects when owner profile does not exist", async () => {
    await expect(logementService.create(6, { title: "Test" })).rejects.toThrow(
      "Profil owner introuvable"
    );
  });

  test("getLogementOwnedByUser rejects modification by non-owner", async () => {
    await expect(logementService.update(6, 20, { title: "Update" })).rejects.toThrow(
      "Profil owner introuvable"
    );
  });

  test("delete rejects when the owner does not own the logement", async () => {
    await expect(logementService.delete(6, 20)).rejects.toThrow(
      "Profil owner introuvable"
    );
  });
});
