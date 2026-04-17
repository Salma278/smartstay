const etudiantRoutes = require("../src/api/etudiant/routes/etudiant");
const ownerRoutes = require("../src/api/owner/routes/owner");
const logementRoutes = require("../src/api/logement/routes/logement");
const colocationRoutes = require("../src/api/colocation/routes/colocation");
const conversationRoutes = require("../src/api/conversation/routes/conversation");
const reservationRoutes = require("../src/api/reservation/routes/reservation");
const notificationRoutes = require("../src/api/notification/routes/notification");

describe("Route policy configuration", () => {
  const findRoute = (routes, path) => routes.find((route) => route.path === path);

  test("etudiant public and admin routes are configured correctly", () => {
    expect(findRoute(etudiantRoutes.routes, "/etudiant/register").config.auth).toBe(false);
    expect(findRoute(etudiantRoutes.routes, "/etudiant/login").config.auth).toBe(false);
    expect(findRoute(etudiantRoutes.routes, "/etudiant/me").config.policies).toEqual([
      "global::authMiddleware",
    ]);
    expect(findRoute(etudiantRoutes.routes, "/etudiant/me").config.auth).toBe(false);
    expect(findRoute(etudiantRoutes.routes, "/etudiants").config.policies).toEqual([
      "global::authMiddleware",
      "global::isAdmin",
    ]);
  });

  test("owner routes require owner or admin access", () => {
    expect(findRoute(ownerRoutes.routes, "/owners").config.policies).toEqual([
      "global::authMiddleware",
      "global::isAdmin",
    ]);
    expect(findRoute(ownerRoutes.routes, "/owner/login").config.auth).toBe(false);
    expect(findRoute(ownerRoutes.routes, "/owner/me").config.policies).toEqual([
      "global::authMiddleware",
      "global::isOwner",
    ]);
    expect(findRoute(ownerRoutes.routes, "/owner/me").config.policies).toContain(
      "global::authMiddleware"
    );
  });

  test("logement routes expose public search and protect owner actions", () => {
    expect(findRoute(logementRoutes.routes, "/logements").config.auth).not.toBe(true);
    expect(findRoute(logementRoutes.routes, "/logements/:id").config.auth).not.toBe(true);
    expect(findRoute(logementRoutes.routes, "/logements/my-logements").config.policies).toEqual([
      "global::authMiddleware",
      "global::isOwner",
    ]);
  });

  test("reservation routes enforce student and owner permissions", () => {
    expect(findRoute(reservationRoutes.routes, "/reservations").config.policies).toEqual([
      "global::authMiddleware",
      "global::isStudent",
    ]);
    expect(findRoute(reservationRoutes.routes, "/reservations/my-reservations").config.policies).toEqual([
      "global::authMiddleware",
      "global::isStudent",
    ]);
    expect(findRoute(reservationRoutes.routes, "/reservations/owner-reservations").config.policies).toEqual([
      "global::authMiddleware",
      "global::isOwner",
    ]);
    expect(findRoute(reservationRoutes.routes, "/reservations/:id/respond").config.policies).toEqual([
      "global::authMiddleware",
      "global::isOwner",
    ]);
    expect(findRoute(reservationRoutes.routes, "/reservations/:id/cancel").config.policies).toEqual([
      "global::authMiddleware",
      "global::isStudent",
    ]);
  });

  test("notification routes require authentication", () => {
    notificationRoutes.routes.forEach((route) => {
      expect(route.config.policies).toEqual(["global::authMiddleware"]);
    });
  });

  test("colocation routes require authenticated students", () => {
    colocationRoutes.routes.forEach((route) => {
      expect(route.config.policies).toEqual([
        "global::authMiddleware",
        "global::isStudent",
      ]);
    });
  });

  test("conversation routes require authentication for all actions", () => {
    conversationRoutes.routes.forEach((route) => {
      expect(route.config.policies).toEqual(["global::authMiddleware"]);
    });
  });
});
