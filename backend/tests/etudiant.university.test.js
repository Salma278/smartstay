"use strict";

const etudiantService = require("../src/api/etudiant/services/etudiant");

describe("etudiantService universityId validation", () => {
  let etudiantFindOneMock;
  let universityFindOneMock;
  let updateMock;

  beforeEach(() => {
    etudiantFindOneMock = jest.fn().mockResolvedValue({
      id: 10,
      nom: "Ali",
      prenom: "Test",
      universityRelation: null,
    });
    universityFindOneMock = jest.fn(({ where }) => {
      if (where?.id === 1) {
        return Promise.resolve({
          id: 1,
          name: "ISI Kef",
          city: "Kef",
          latitude: 36.1781,
          longitude: 8.7049,
        });
      }
      return Promise.resolve(null);
    });
    updateMock = jest.fn().mockResolvedValue({
      id: 10,
      nom: "Ali",
      prenom: "Test",
      universityRelation: {
        id: 1,
        name: "ISI Kef",
        city: "Kef",
        latitude: 36.1781,
        longitude: 8.7049,
      },
    });

    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::etudiant.etudiant") {
            return { findOne: etudiantFindOneMock, findMany: jest.fn() };
          }
          if (uid === "api::university.university") {
            return { findOne: universityFindOneMock };
          }
          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      entityService: {
        update: updateMock,
      },
      log: { warn: jest.fn(), error: jest.fn() },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("profile update rejects invalid universityId", async () => {
    await expect(
      etudiantService.updateByUser(5, { universityId: 999 })
    ).rejects.toThrow("universityId introuvable");
  });

  test("profile update accepts valid universityId", async () => {
    const result = await etudiantService.updateByUser(5, { universityId: 1 });
    expect(updateMock).toHaveBeenCalled();
    expect(result.universityId).toBe(1);
    expect(result.university.name).toBe("ISI Kef");
  });
});
