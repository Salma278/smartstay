jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 9001 }),
}));

const service = require("../src/api/colocation-post/services/colocation-post");

describe("colocation-post service - contactUser", () => {
  const CHAT_UID = "api::roommate-chat.roommate-chat";
  const MESSAGE_UID = "api::roommate-message.roommate-message";

  const setupStrapi = ({
    currentUserId = 1,
    targetUserId = 2,
    existingChats = [],
    latestTargetPost = { id: 501, user: { id: 2 }, city: "Tunis", budget: 300, logementType: "colocation", status: "active" },
    knownUsers = [1, 2],
  } = {}) => {
    const chatFindMany = jest.fn().mockResolvedValue(existingChats);
    const chatFindOne = jest.fn(({ where }) => {
      const byParticipantAndPost =
        where?.participantKey && where?.colocationPost !== undefined;
      if (!byParticipantAndPost) return null;
      return null;
    });

    const postFindOne = jest.fn(({ where }) => {
      if (where?.id !== undefined) {
        if (latestTargetPost && Number(where.id) === Number(latestTargetPost.id)) {
          return latestTargetPost;
        }
        return null;
      }
      if (where?.user !== undefined && where?.status === "active") {
        if (
          latestTargetPost &&
          Number(where.user) === Number(targetUserId) &&
          latestTargetPost.status === "active"
        ) {
          return latestTargetPost;
        }
        return null;
      }
      return null;
    });

    const studentFindOne = jest.fn(({ where }) => {
      if (Number(where?.user) === Number(currentUserId)) {
        return { id: 101, user: currentUserId };
      }
      return null;
    });

    const userFindOne = jest.fn(({ where }) => {
      const id = Number(where?.id || 0);
      if (knownUsers.includes(id)) {
        return { id, username: `user${id}`, email: `u${id}@mail.com` };
      }
      return null;
    });

    const entityCreate = jest.fn(async (uid, payload) => {
      if (uid === CHAT_UID) {
        return {
          id: 7001,
          users: [{ id: currentUserId, username: `user${currentUserId}` }, { id: targetUserId, username: `user${targetUserId}` }],
          lastMessage: payload?.data?.lastMessage || "",
          lastMessageAt: payload?.data?.lastMessageAt || null,
          contactStatus: payload?.data?.contactStatus || "pending",
          contactRequestedBy: payload?.data?.contactRequestedBy || currentUserId,
          colocationPost: payload?.data?.colocationPost || null,
        };
      }
      if (uid === MESSAGE_UID) {
        return { id: 8001 };
      }
      return { id: 9999 };
    });

    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::etudiant.etudiant") return { findOne: studentFindOne };
          if (uid === "plugin::users-permissions.user") return { findOne: userFindOne };
          if (uid === "api::roommate-chat.roommate-chat") {
            return { findMany: chatFindMany, findOne: chatFindOne };
          }
          if (uid === "api::colocation-post.colocation-post") return { findOne: postFindOne };
          return { findOne: jest.fn().mockResolvedValue(null), findMany: jest.fn().mockResolvedValue([]) };
        }),
      },
      entityService: {
        create: entityCreate,
      },
      log: {
        info: jest.fn(),
        warn: jest.fn(),
        error: jest.fn(),
      },
    };

    return { chatFindMany, postFindOne, entityCreate };
  };

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("returns existing chat and does not create duplicate", async () => {
    const existingChat = {
      id: 42,
      participantKey: "1:2",
      contactStatus: "pending",
      colocationPost: { id: 501 },
    };
    const { entityCreate } = setupStrapi({ existingChats: [existingChat] });

    const result = await service.contactUser(1, 2);

    expect(result.chat.id).toBe(42);
    expect(result.chat.postId).toBe(501);
    expect(entityCreate).not.toHaveBeenCalled();
  });

  test("creates chat from latest active target post when none exists", async () => {
    const { postFindOne, entityCreate } = setupStrapi({
      existingChats: [],
      latestTargetPost: {
        id: 777,
        user: { id: 2, username: "target" },
        city: "Sfax",
        budget: 350,
        logementType: "colocation",
        status: "active",
      },
    });

    const result = await service.contactUser(1, 2);

    expect(result.chat.id).toBe(7001);
    expect(result.chat.postId).toBe(777);
    expect(postFindOne).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({ user: 2, status: "active" }),
      })
    );
    expect(entityCreate).toHaveBeenCalledWith(
      CHAT_UID,
      expect.objectContaining({
        data: expect.objectContaining({ colocationPost: 777 }),
      })
    );
  });

  test("rejects self contact", async () => {
    setupStrapi();
    await expect(service.contactUser(1, 1)).rejects.toThrow(
      "Impossible de contacter votre propre profil"
    );
  });

  test("rejects when target user is not found", async () => {
    setupStrapi({ knownUsers: [1] });
    await expect(service.contactUser(1, 2)).rejects.toThrow(
      "Utilisateur introuvable"
    );
  });

  test("rejects when target has no active colocation post", async () => {
    setupStrapi({ latestTargetPost: null });
    await expect(service.contactUser(1, 2)).rejects.toThrow(
      "Aucune publication colocation active pour cet utilisateur"
    );
  });
});

