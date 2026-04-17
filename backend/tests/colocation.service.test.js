const colocationService = require("../src/api/colocation/services/colocation");

describe("colocationService", () => {
  beforeEach(() => {
    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::etudiant.etudiant") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.user === 1) {
                  return { id: 10, user: 1, budget: 500, gender: "female", duration: "3 months", smoking: false, pets: false, cleanliness: "average" };
                }
                if (where.id === 20) {
                  return { id: 20, user: 2, budget: 520, gender: "female", duration: "3 months", smoking: false, pets: false, cleanliness: "average" };
                }
                return null;
              }),
            };
          }
          if (uid === "api::colocation.colocation") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.requester === 10 && where.receiver === 20 && where.status === "pending") {
                  return { id: 30 };
                }
                return null;
              }),
            };
          }
          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      entityService: {
        create: jest.fn().mockResolvedValue({ id: 40, status: "pending" }),
        update: jest.fn().mockResolvedValue({ id: 40, status: "accepted" }),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("createRequest rejects missing receiverId", async () => {
    await expect(colocationService.createRequest(1, {})).rejects.toThrow("receiverId est requis");
  });

  test("createRequest rejects self-request", async () => {
    await expect(colocationService.createRequest(1, { receiverId: 10 })).rejects.toThrow(
      "Vous ne pouvez pas vous envoyer une demande à vous-même"
    );
  });

  test("createRequest rejects duplicate pending request", async () => {
    await expect(colocationService.createRequest(1, { receiverId: 20 })).rejects.toThrow(
      "Une demande en attente existe déjà"
    );
  });

  test("respondToRequest rejects invalid status", async () => {
    global.strapi.db.query.mockImplementation((uid) => {
      if (uid === "api::etudiant.etudiant") {
        return {
          findOne: jest.fn().mockResolvedValue({ id: 20, user: 2 }),
        };
      }
      if (uid === "api::colocation.colocation") {
        return {
          findOne: jest.fn().mockResolvedValue({ id: 40, receiver: { id: 20 } }),
        };
      }
      return { findOne: jest.fn().mockResolvedValue(null) };
    });

    await expect(colocationService.respondToRequest(2, 40, { status: "maybe" })).rejects.toThrow(
      "Le statut doit être accepted ou rejected"
    );
  });
});
