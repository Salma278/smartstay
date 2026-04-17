const authMiddleware = require("../src/policies/authMiddleware");
const isOwner = require("../src/policies/isOwner");
const isStudent = require("../src/policies/isStudent");
const { UnauthorizedError, ForbiddenError } = require("@strapi/utils").errors;

describe("backend policies", () => {
  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("authMiddleware rejects missing authorization header", async () => {
    const policyContext = { request: { header: {}, headers: {} } };
    await expect(authMiddleware(policyContext, {}, { strapi: {} })).rejects.toThrow(
      "Token manquant ou invalide"
    );
  });

  test("authMiddleware rejects invalid token", async () => {
    global.strapi = {
      plugins: {
        "users-permissions": {
          services: {
            jwt: { verify: jest.fn().mockRejectedValue(new Error("Invalid token")) },
          },
        },
      },
    };

    const policyContext = { request: { header: { authorization: "Bearer bad.token" }, headers: {} } };
    await expect(authMiddleware(policyContext, {}, { strapi: global.strapi })).rejects.toThrow(
      "Authentification échouée"
    );
  });

  test("authMiddleware authenticates valid token and loads the user", async () => {
    global.strapi = {
      plugins: {
        "users-permissions": {
          services: {
            jwt: {
              verify: jest.fn().mockResolvedValue({ id: 7 }),
            },
          },
        },
      },
      db: {
        query: jest.fn().mockReturnValue({
          findOne: jest.fn().mockResolvedValue({
            id: 7,
            email: "test@example.com",
            blocked: false,
            user_role: "student",
          }),
        }),
      },
    };

    const policyContext = {
      request: { header: { authorization: "Bearer good.token" }, headers: {} },
      state: {},
    };

    await expect(authMiddleware(policyContext, {}, { strapi: global.strapi })).resolves.toBe(true);
    expect(policyContext.state.user).toEqual(expect.objectContaining({ id: 7 }));
  });

  test("isOwner rejects users who are not owners", async () => {
    global.strapi = {
      db: {
        query: jest.fn().mockReturnValue({
          findOne: jest.fn().mockResolvedValue({
            id: 7,
            blocked: false,
            user_role: "student",
          }),
        }),
      },
    };
    const context = { state: { user: { id: 7 } } };

    await expect(isOwner(context, {}, { strapi: global.strapi })).rejects.toThrow(
      ForbiddenError
    );
  });

  test("isOwner allows owner users", async () => {
    global.strapi = {
      db: {
        query: jest.fn().mockReturnValue({
          findOne: jest.fn().mockResolvedValue({
            id: 7,
            blocked: false,
            user_role: "owner",
          }),
        }),
      },
    };
    const context = { state: { user: { id: 7 } } };
    await expect(isOwner(context, {}, { strapi: global.strapi })).resolves.toBe(true);
    expect(context.state.user).toEqual(expect.objectContaining({ id: 7 }));
  });

  test("isStudent rejects users who are not students", async () => {
    global.strapi = {
      db: {
        query: jest.fn().mockReturnValue({
          findOne: jest.fn().mockResolvedValue({
            id: 8,
            blocked: false,
            user_role: "owner",
          }),
        }),
      },
    };
    const context = { state: { user: { id: 8 } } };

    await expect(isStudent(context, {}, { strapi: global.strapi })).rejects.toThrow(
      ForbiddenError
    );
  });

  test("isStudent allows student users", async () => {
    global.strapi = {
      db: {
        query: jest.fn().mockReturnValue({
          findOne: jest.fn().mockResolvedValue({
            id: 8,
            blocked: false,
            user_role: "student",
          }),
        }),
      },
    };
    const context = { state: { user: { id: 8 } } };
    await expect(isStudent(context, {}, { strapi: global.strapi })).resolves.toBe(true);
    expect(context.state.user).toEqual(expect.objectContaining({ id: 8 }));
  });
});
