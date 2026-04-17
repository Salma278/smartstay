jest.mock("../src/policies/authMiddleware");

const authMiddleware = require("../src/policies/authMiddleware");
const userProtection = require("../src/policies/userProtection");

describe("userProtection policy", () => {
  beforeEach(() => {
    authMiddleware.mockResolvedValue(true);
  });

  afterEach(() => {
    jest.resetAllMocks();
  });

  test("allows authenticated user when there are no forbidden fields", async () => {
    const policyContext = {
      request: { method: "PUT", body: { username: "bob" } },
      state: {},
    };

    await expect(
      userProtection(policyContext, {}, { strapi: {} })
    ).resolves.toBe(true);
  });

  test("rejects requests with forbidden fields in the body", async () => {
    const policyContext = {
      request: { method: "PUT", body: { role: "admin" } },
      state: {},
    };

    await expect(
      userProtection(policyContext, {}, { strapi: {} })
    ).rejects.toThrow("Modification des champs sensibles interdite");
  });

  test("rejects forbidden fields inside data payloads", async () => {
    const policyContext = {
      request: {
        method: "PUT",
        body: { data: { blocked: true } },
      },
      state: {},
    };

    await expect(
      userProtection(policyContext, {}, { strapi: {} })
    ).rejects.toThrow("Modification des champs sensibles interdite");
  });
});
