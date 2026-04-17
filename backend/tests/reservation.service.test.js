jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue(true),
}));

const reservationService = require("../src/api/reservation/services/reservation");
const notificationService = require("../src/api/notification/services/notification");

describe("reservationService notifications", () => {
  beforeEach(() => {
    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::etudiant.etudiant") {
            return {
              findOne: jest.fn().mockResolvedValue({ id: 10, user: 1 }),
            };
          }
          if (uid === "api::logement.logement") {
            return {
              findOne: jest.fn().mockResolvedValue({
                id: 20,
                owner: { id: 5, user: { id: 5 } },
                images: [],
              }),
            };
          }
          if (uid === "api::owner.owner") {
            return {
              findOne: jest.fn().mockResolvedValue({ id: 5, user: 5 }),
            };
          }
          if (uid === "api::reservation.reservation") {
            return {
              findOne: jest.fn().mockResolvedValue({
                id: 30,
                student: { id: 10, user: { id: 1 } },
                logement: { id: 20, owner: { id: 5, user: { id: 5 } } },
                status: "pending",
                type: "booking",
              }),
            };
          }
          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      entityService: {
        create: jest.fn().mockResolvedValue({
          id: 30,
          type: "booking",
          status: "pending",
          student: { id: 10, user: { id: 1 } },
          logement: { id: 20, owner: { id: 5, user: { id: 5 } } },
        }),
        update: jest.fn().mockResolvedValue({
          id: 30,
          type: "booking",
          status: "accepted",
          student: { id: 10, user: { id: 1 } },
          logement: { id: 20, owner: { id: 5, user: { id: 5 } } },
        }),
      },
      log: { error: jest.fn() },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test("create sends a notification to the owner", async () => {
    const reservation = await reservationService.create(1, {
      logementId: 20,
      type: "booking",
      message: "Test réservation",
    });

    expect(reservation).toBeDefined();
    expect(notificationService.createNotification).toHaveBeenCalledWith({
      userId: 5,
      title: "Nouvelle demande de réservation",
      message: expect.stringContaining("Une nouvelle demande de réservation"),
      type: "reservation",
      dataRefId: 30,
      dataRefType: "reservation",
    });
  });

  test("respond sends a notification to the student", async () => {
    const reservation = await reservationService.respond(5, 30, {
      status: "accepted",
      ownerResponseMessage: "Ok",
    });

    expect(reservation).toBeDefined();
    expect(notificationService.createNotification).toHaveBeenCalledWith({
      userId: 1,
      title: expect.stringContaining("Demande de réservation acceptée"),
      message: expect.stringContaining("Votre demande de réservation a été acceptée"),
      type: "reservation",
      dataRefId: 30,
      dataRefType: "reservation",
    });
  });

  test("cancel sends a notification to the owner", async () => {
    const reservation = await reservationService.cancel(1, 30);

    expect(reservation).toBeDefined();
    expect(notificationService.createNotification).toHaveBeenCalledWith({
      userId: 5,
      title: "Réservation annulée",
      message: "La réservation a été annulée par l'étudiant.",
      type: "reservation",
      dataRefId: 30,
      dataRefType: "reservation",
    });
  });

  test("create rejects a reservation without logementId", async () => {
    await expect(
      reservationService.create(1, { type: "booking", message: "Test" })
    ).rejects.toThrow("logementId est requis");
  });

  test("create rejects an invalid reservation type", async () => {
    await expect(
      reservationService.create(1, { logementId: 20, type: "invalid" })
    ).rejects.toThrow("type doit être visit ou booking");
  });

  test("respond rejects invalid status values", async () => {
    await expect(
      reservationService.respond(5, 30, { status: "maybe" })
    ).rejects.toThrow("Le statut doit être accepted, rejected ou completed");
  });

  test("cancel rejects reservation cancellation by a non-owner student", async () => {
    global.strapi.db.query = jest.fn((uid) => {
      if (uid === "api::etudiant.etudiant") {
        return { findOne: jest.fn().mockResolvedValue({ id: 99, user: 99 }) };
      }
      if (uid === "api::reservation.reservation") {
        return {
          findOne: jest.fn().mockResolvedValue({
            id: 30,
            student: { id: 10, user: { id: 1 } },
            logement: { id: 20, owner: { id: 5, user: { id: 5 } } },
            status: "pending",
            type: "booking",
          }),
        };
      }
      return { findOne: jest.fn().mockResolvedValue(null) };
    });

    await expect(reservationService.cancel(99, 30)).rejects.toThrow(
      "Vous ne pouvez pas annuler cette demande"
    );
  });
});
