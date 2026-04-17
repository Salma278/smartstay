const authService = require("../src/api/auth/services/auth");

describe("authService.updateProfile", () => {
  const user = {
    id: 1,
    email: "test@example.com",
    username: "testuser",
    blocked: false,
  };

  beforeEach(() => {
    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "plugin::users-permissions.user") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.id === 1) {
                  return user;
                }
                if (where.email === "existing@example.com") {
                  return { id: 2, email: "existing@example.com" };
                }
                if (where.username === "existinguser") {
                  return { id: 2, username: "existinguser" };
                }
                return null;
              }),
              update: jest.fn(({ where, data }) => ({ id: where.id, ...user, ...data })),
            };
          }

          return {
            findOne: jest.fn().mockResolvedValue(null),
            update: jest.fn().mockResolvedValue(null),
          };
        }),
      },
      plugins: {
        "users-permissions": {
          services: {
            jwt: {
              verify: jest.fn(),
            },
            user: {
              validatePassword: jest.fn(),
              edit: jest.fn(),
            },
          },
        },
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("throws when trying to update forbidden profile fields", async () => {
    await expect(
      authService.updateProfile(1, { blocked: true })
    ).rejects.toThrow("Modification des champs sensibles interdite");
  });

  test("throws when provided invalid profile payload", async () => {
    await expect(authService.updateProfile(1, null)).rejects.toThrow(
      "Données de profil invalides"
    );
  });

  test("throws when email value is invalid", async () => {
    await expect(
      authService.updateProfile(1, { email: "invalid-email" })
    ).rejects.toThrow("Email invalide");
  });
});

describe("authService forgot password flow", () => {
  const baseUser = {
    id: 7,
    email: "student@example.com",
    username: "student.user",
    password: "hashed-password",
    user_role: "student",
    resetPasswordToken: null,
  };

  let userRecord;
  let userQuery;
  let sentEmails;
  let editMock;
  let flowAuthService;

  beforeEach(() => {
    jest.resetModules();
    userRecord = { ...baseUser };
    sentEmails = [];
    editMock = jest.fn().mockResolvedValue({});

    userQuery = {
      findOne: jest.fn(async ({ where }) => {
        if (where.id === userRecord.id) {
          return userRecord;
        }

        if (where.email === userRecord.email) {
          return userRecord;
        }

        return null;
      }),
      update: jest.fn(async ({ where, data }) => {
        if (where.id === userRecord.id) {
          userRecord = { ...userRecord, ...data };
        }

        return userRecord;
      }),
    };

    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "plugin::users-permissions.user") {
            return userQuery;
          }

          return {
            findOne: jest.fn().mockResolvedValue(null),
            update: jest.fn().mockResolvedValue(null),
          };
        }),
      },
      plugins: {
        "users-permissions": {
          services: {
            jwt: {
              verify: jest.fn(),
            },
            user: {
              validatePassword: jest.fn().mockResolvedValue(true),
              edit: editMock,
            },
          },
        },
      },
    };

    global.strapi.log = {
      error: jest.fn(),
    };

    jest.doMock("../src/utils/email", () => ({
      sendEmail: jest.fn(async (...args) => {
        sentEmails.push(args);
        return { messageId: "mock-message-id" };
      }),
    }));

    flowAuthService = require("../src/api/auth/services/auth");
  });

  afterEach(() => {
    jest.dontMock("../src/utils/email");
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("sends a six-digit code by email for a student account", async () => {
    const result = await flowAuthService.forgotPassword('student@example.com');

    expect(result).toEqual({
      message:
        'Si un compte existe avec cette adresse email, un code de réinitialisation a été envoyé',
    });
    expect(sentEmails).toHaveLength(1);
    expect(sentEmails[0][0]).toBe("student@example.com");

    const storedPayload = JSON.parse(userRecord.resetPasswordToken);
    expect(storedPayload.code).toMatch(/^\d{6}$/);
    expect(storedPayload.expiresAt).toBeGreaterThan(Date.now());
    expect(sentEmails[0][2]).toContain(storedPayload.code);
  });

  test("verifies the stored reset code", async () => {
    userRecord.resetPasswordToken = JSON.stringify({
      code: "123456",
      expiresAt: Date.now() + 60_000,
    });

    await expect(
      flowAuthService.verifyResetCode("student@example.com", "123456")
    ).resolves.toEqual({ message: "Code vérifié" });
  });

  test("resets the password with email and code, then clears the token", async () => {
    userRecord.resetPasswordToken = JSON.stringify({
      code: "654321",
      expiresAt: Date.now() + 60_000,
    });

    const result = await flowAuthService.resetPassword(
      "student@example.com",
      "654321",
      "Password123"
    );

    expect(result).toEqual({ message: "Mot de passe réinitialisé" });
    expect(editMock).toHaveBeenCalledWith(userRecord.id, {
      password: "Password123",
    });
    expect(userRecord.resetPasswordToken).toBeNull();
  });

  test("rejects expired codes", async () => {
    userRecord.resetPasswordToken = JSON.stringify({
      code: "654321",
      expiresAt: Date.now() - 1_000,
    });

    await expect(
      flowAuthService.verifyResetCode("student@example.com", "654321")
    ).rejects.toThrow("Le code de réinitialisation a expiré");
  });

  test("does not reveal when the email does not exist", async () => {
    const result = await flowAuthService.forgotPassword('unknown@example.com');

    expect(result).toEqual({
      message:
        'Si un compte existe avec cette adresse email, un code de réinitialisation a été envoyé',
    });
    expect(sentEmails).toHaveLength(0);
  });
});
