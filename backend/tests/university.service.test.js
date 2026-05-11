"use strict";

const universityService = require("../src/api/university/services/university");

describe("universityService", () => {
  let findManyMock;
  let findOneMock;

  beforeEach(() => {
    findManyMock = jest.fn().mockResolvedValue([
      { id: 1, name: "ISI Kef", category: "faculty", city: "Kef", latitude: 36.1781, longitude: 8.7049 },
      { id: 2, name: "Université de Jendouba", category: "university", city: "Jendouba", latitude: 36.5006, longitude: 8.7803 },
      { id: 3, name: "ESPRIT", category: "private_faculty", city: "Ariana", latitude: 36.9, longitude: 10.189 },
    ]);
    findOneMock = jest.fn(({ where }) => {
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
    global.strapi = {
      db: {
        query: jest.fn(() => ({
          findMany: findManyMock,
          findOne: findOneMock,
        })),
      },
      entityService: {
        create: jest.fn().mockResolvedValue({
          id: 3,
          name: "Faculté des Sciences de Jendouba",
          city: "Jendouba",
          latitude: 36.5034,
          longitude: 8.7762,
        }),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("GET /api/universities style findAll returns seeded list", async () => {
    const data = await universityService.findAll({});
    expect(Array.isArray(data)).toBe(true);
    expect(data.length).toBeGreaterThan(0);
  });

  test("GET /api/universities?city=Jendouba style filtering", async () => {
    await universityService.findAll({ city: "Jendouba" });
    const callArgs = findManyMock.mock.calls[0][0];
    expect(callArgs.where.city.$containsi).toBe("Jendouba");
  });

  test("GET /api/universities/:id returns one", async () => {
    const item = await universityService.findOne(1);
    expect(item.name).toBe("ISI Kef");
  });

  test("POST validation rejects invalid coordinates", async () => {
    await expect(
      universityService.create({
        name: "X",
        city: "Y",
        latitude: 190,
        longitude: 10,
      })
    ).rejects.toThrow("latitude doit être entre -90 et 90");
  });

  test("GET /api/universities/grouped style returns grouped buckets", async () => {
    const grouped = await universityService.findGrouped({});
    expect(Array.isArray(grouped.universities)).toBe(true);
    expect(Array.isArray(grouped.faculties)).toBe(true);
    expect(Array.isArray(grouped.privateFaculties)).toBe(true);
    expect(grouped.universities.length).toBe(1);
    expect(grouped.faculties.length).toBe(1);
    expect(grouped.privateFaculties.length).toBe(1);
  });
});
