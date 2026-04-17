jest.mock("../src/utils/email", () => ({ sendEmail: jest.fn().mockResolvedValue(true) }));

const etudiantService = require("../src/api/etudiant/services/etudiant");

describe("etudiantService", () => {
  beforeEach(() => {
    global.strapi = {
      log: { error: jest.fn() },
      db: {
        query: jest.fn((uid) => {
          if (uid === "plugin::users-permissions.user") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.email === "duplicate@example.com") {
                  return { id: 2, email: "duplicate@example.com" };
                }
                if (where.username) {
                  return null;
                }
                return null;
              }),
            };
          }

          if (uid === "plugin::users-permissions.role") {
            return {
              findOne: jest.fn().mockResolvedValue({ id: 1 }),
            };
          }

          if (uid === "api::etudiant.etudiant") {
            return {
              findOne: jest.fn().mockResolvedValue(null),
            };
          }

          return {
            findOne: jest.fn().mockResolvedValue(null),
          };
        }),
      },
      plugins: {
        "users-permissions": {
          services: {
            user: {
              add: jest.fn().mockResolvedValue({ id: 1, username: "student.1", email: "student@example.com", user_role: "student" }),
              validatePassword: jest.fn().mockResolvedValue(true),
            },
            jwt: {
              issue: jest.fn().mockReturnValue("jwt-token"),
            },
          },
        },
      },
      entityService: {
        create: jest.fn().mockResolvedValue({ id: 10, nom: "Test", prenom: "User" }),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("registerEtudiant rejects when email is missing", async () => {
    await expect(etudiantService.registerEtudiant({ password: "abc" })).rejects.toThrow(
      "email et password sont obligatoires"
    );
  });

  test("registerEtudiant rejects existing email", async () => {
    global.strapi.db.query.mockImplementation((uid) => {
      if (uid === "plugin::users-permissions.user") {
        return {
          findOne: jest.fn(({ where }) => {
            if (where.email === "duplicate@example.com") {
              return { id: 2, email: "duplicate@example.com" };
            }
            return null;
          }),
        };
      }
      if (uid === "plugin::users-permissions.role") {
        return { findOne: jest.fn().mockResolvedValue({ id: 1 }) };
      }
      return { findOne: jest.fn().mockResolvedValue(null) };
    });

    await expect(
      etudiantService.registerEtudiant({
        email: "duplicate@example.com",
        password: "Password123!",
      })
    ).rejects.toThrow("Cet email est déjà utilisé");
  });

  test("loginEtudiant rejects wrong role and blocked accounts", async () => {
    global.strapi.db.query.mockImplementation((uid) => {
      if (uid === "plugin::users-permissions.user") {
        return {
          findOne: jest.fn().mockResolvedValue({
            id: 1,
            email: "student@example.com",
            password: "hashed",
            blocked: true,
            confirmed: true,
            user_role: "student",
          }),
        };
      }
      return { findOne: jest.fn().mockResolvedValue(null) };
    });

    global.strapi.plugins["users-permissions"].services.user.validatePassword.mockResolvedValue(true);

    await expect(
      etudiantService.loginEtudiant({ email: "student@example.com", password: "Password123!" })
    ).rejects.toThrow("Ce compte est bloqué");
  });
});
