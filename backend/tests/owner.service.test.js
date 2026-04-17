jest.mock("../src/utils/email", () => ({ sendEmail: jest.fn().mockResolvedValue(true) }));

const ownerService = require("../src/api/owner/services/owner");

describe("ownerService", () => {
  beforeEach(() => {
    global.strapi = {
      log: { error: jest.fn() },
      db: {
        query: jest.fn((uid) => {
          if (uid === "plugin::users-permissions.user") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.email === "blocked@example.com") {
                  return { id: 1, email: "blocked@example.com", password: "hashed", blocked: true, confirmed: true, user_role: "owner" };
                }
                if (where.email === "owner@example.com") {
                  return { id: 2, email: "owner@example.com", password: "hashed", blocked: false, confirmed: true, user_role: "owner" };
                }
                return null;
              }),
            };
          }
          if (uid === "api::owner.owner") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.user === 2) {
                  return { id: 10, user: 2 };
                }
                return null;
              }),
            };
          }
          if (uid === "plugin::users-permissions.role") {
            return { findOne: jest.fn().mockResolvedValue({ id: 1 }) };
          }
          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      plugins: {
        "users-permissions": {
          services: {
            user: {
              validatePassword: jest.fn().mockResolvedValue(true),
              add: jest.fn().mockResolvedValue({ id: 2, username: "owner_123", email: "owner@example.com", user_role: "owner" }),
            },
            jwt: {
              issue: jest.fn().mockReturnValue("owner-jwt"),
            },
          },
        },
      },
      entityService: {
        create: jest.fn().mockResolvedValue({ id: 20, address: "Rue", agencyName: "Test Agency", user: 2 }),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("login rejects blocked owner accounts", async () => {
    await expect(
      ownerService.login({ email: "blocked@example.com", password: "Password123!" })
    ).rejects.toThrow("Ce compte est bloqué");
  });

  test("login rejects non-owner role", async () => {
    global.strapi.db.query.mockImplementation((uid) => {
      if (uid === "plugin::users-permissions.user") {
        return {
          findOne: jest.fn().mockResolvedValue({
            id: 3,
            email: "other@example.com",
            password: "hashed",
            blocked: false,
            confirmed: true,
            user_role: "student",
          }),
        };
      }
      return { findOne: jest.fn().mockResolvedValue(null) };
    });

    await expect(
      ownerService.login({ email: "other@example.com", password: "Password123!" })
    ).rejects.toThrow("Accès refusé : ce compte n'est pas un owner");
  });

  test("create rejects missing email and password", async () => {
    await expect(ownerService.create({ username: "owner" })).rejects.toThrow(
      "email et password sont requis"
    );
  });
});
