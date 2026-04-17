const adminService = require("../src/api/admin/services/admin");

describe("adminService.setUserBlocked", () => {
  beforeEach(() => {
    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "plugin::users-permissions.user") {
            return {
              findOne: jest.fn(({ where }) => {
                if (where.id === 1) {
                  return { id: 1, user_role: "student", blocked: false };
                }
                if (where.id === 2) {
                  return { id: 2, user_role: "admin", blocked: false };
                }
                return null;
              }),
              update: jest.fn(({ where, data }) => ({ id: where.id, user_role: where.id === 2 ? "admin" : "student", ...data })),
            };
          }
          return {
            findOne: jest.fn().mockResolvedValue(null),
            update: jest.fn().mockResolvedValue(null),
          };
        }),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("updates blocked status for a non-admin user", async () => {
    const updated = await adminService.setUserBlocked(1, true);

    expect(updated).toEqual({ id: 1, user_role: "student", blocked: true });
    expect(global.strapi.db.query).toHaveBeenCalledWith("plugin::users-permissions.user");
  });

  test("throws when the user is not found", async () => {
    await expect(adminService.setUserBlocked(999, true)).rejects.toThrow("Utilisateur introuvable");
  });

  test("throws when trying to block or unblock an admin user", async () => {
    await expect(adminService.setUserBlocked(2, true)).rejects.toThrow(
      "Impossible de bloquer ou débloquer un administrateur"
    );
  });
});
