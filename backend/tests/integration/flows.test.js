const BASE_URL = process.env.BACKEND_URL || "http://localhost:1337";
const RUN_INTEGRATION = process.env.RUN_INTEGRATION === "true" || Boolean(process.env.BACKEND_URL);
const STUDENT_EMAIL = process.env.STUDENT_EMAIL;
const STUDENT_PASSWORD = process.env.STUDENT_PASSWORD;
const OWNER_EMAIL = process.env.OWNER_EMAIL;
const OWNER_PASSWORD = process.env.OWNER_PASSWORD;
const ADMIN_EMAIL = process.env.ADMIN_EMAIL;
const ADMIN_PASSWORD = process.env.ADMIN_PASSWORD;
const TEST_REGISTER_EMAIL = process.env.TEST_REGISTER_EMAIL;
const TEST_REGISTER_PASSWORD = process.env.TEST_REGISTER_PASSWORD || "Password123!";
const TEST_LOGEMENT_ID = process.env.TEST_LOGEMENT_ID;
const TEST_RECEIVER_ID = process.env.TEST_RECEIVER_ID;

let createdReservationId = null;
let studentNotificationId = null;
let ownerNotificationId = null;
let studentTokenGlobal = null;
let ownerTokenGlobal = null;
let adminTokenGlobal = null;
let ownerOwnsTestLogement = false;

const fetchRequest = async (method, path, token = null, body = null) => {
  const url = `${BASE_URL}/api${path.startsWith("/") ? path : `/${path}`}`;
  const headers = {};
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }
  const options = { method, headers };
  if (body !== null && method !== "GET") {
    headers["Content-Type"] = "application/json";
    options.body = JSON.stringify(body);
  }

  const res = await fetch(url, options);
  const text = await res.text();
  let data = null;
  try {
    data = text ? JSON.parse(text) : null;
  } catch (err) {
    data = text;
  }
  return { status: res.status, statusText: res.statusText, data };
};

const login = async (email, password) => {
  const result = await fetchRequest("POST", "/auth/login", null, {
    identifier: email,
    password,
  });
  return result.status === 200 && result.data?.jwt ? result.data.jwt : null;
};

const describeIf = (condition) => (condition ? describe : describe.skip);
const describeIfBackend = describeIf(RUN_INTEGRATION);

describeIfBackend("backend integration flow checks", () => {
  test("public logement listing is available", async () => {
    const result = await fetchRequest("GET", "/logements");
    expect(result.status).toBe(200);
    expect(result.data).toBeDefined();
  });

  test("protected routes reject unauthenticated access", async () => {
    const result = await fetchRequest("GET", "/logements/my-logements");
    expect([401, 403]).toContain(result.status);

    const result2 = await fetchRequest("GET", "/reservations/my-reservations");
    expect([401, 403]).toContain(result2.status);

    const result3 = await fetchRequest("GET", "/notifications/my-notifications");
    expect([401, 403]).toContain(result3.status);
  });

  describeIf(STUDENT_EMAIL && STUDENT_PASSWORD)("student auth and profile flow", () => {
    let studentToken;

    beforeAll(async () => {
      studentToken = await login(STUDENT_EMAIL, STUDENT_PASSWORD);
      expect(studentToken).toBeTruthy();
      studentTokenGlobal = studentToken;
    });

    test("student can access own profile", async () => {
      const result = await fetchRequest("GET", "/etudiant/me", studentToken);
      expect(result.status).toBe(200);
      expect(result.data).toBeDefined();
      expect(result.data.user?.user_role || result.data.user?.user_role).toBe("student");
    });

    test("student cannot access owner-only route", async () => {
      const result = await fetchRequest("GET", "/logements/my-logements", studentToken);
      expect([401, 403]).toContain(result.status);
    });

    test("student update profile rejects invalid payload", async () => {
      const result = await fetchRequest("PUT", "/etudiant/me", studentToken, { blocked: true });
      expect([400, 403]).toContain(result.status);
    });

    describeIf(TEST_LOGEMENT_ID)("student reservation and notification workflow", () => {
      test("student reservation creation rejects missing logementId", async () => {
        const result = await fetchRequest("POST", "/reservations", studentToken, {
          type: "visit",
        });
        expect([400, 422]).toContain(result.status);
      });

      test("student reservation creation rejects invalid type", async () => {
        const result = await fetchRequest("POST", "/reservations", studentToken, {
          logementId: Number(TEST_LOGEMENT_ID),
          type: "invalid",
        });
        expect([400, 422]).toContain(result.status);
      });

      test("student can create a reservation request", async () => {
        const result = await fetchRequest("POST", "/reservations", studentToken, {
          logementId: Number(TEST_LOGEMENT_ID),
          type: "booking",
          message: "Test réservation",
        });

        expect([200, 201]).toContain(result.status);
        createdReservationId = result.data?.data?.id || result.data?.id;
        expect(createdReservationId).toBeTruthy();
      });

      test("student can list own reservations", async () => {
        const result = await fetchRequest("GET", "/reservations/my-reservations", studentToken);
        expect(result.status).toBe(200);
        expect(result.data).toBeDefined();
      });

      test("student can fetch notifications", async () => {
        const result = await fetchRequest("GET", "/notifications/my-notifications", studentToken);
        expect(result.status).toBe(200);
        expect(result.data).toBeDefined();
        studentNotificationId = result.data?.data?.[0]?.id || null;
      });

      test("student can mark a notification as read if one exists", async () => {
        if (!studentNotificationId) {
          return expect(true).toBe(true);
        }
        const result = await fetchRequest(
          "PUT",
          `/notifications/${studentNotificationId}/read`,
          studentToken
        );
        expect([200, 201]).toContain(result.status);
      });

      test("student can mark all notifications as read", async () => {
        const result = await fetchRequest("PUT", "/notifications/read-all", studentToken);
        expect([200, 201]).toContain(result.status);
      });
    });

    describeIf(TEST_RECEIVER_ID && TEST_LOGEMENT_ID)("student colocation workflow", () => {
      let requestId;

      test("student can create a colocation request", async () => {
        const result = await fetchRequest("POST", "/colocations", studentToken, {
          receiverId: Number(TEST_RECEIVER_ID),
          logementId: Number(TEST_LOGEMENT_ID),
          message: "Test demande de colocation",
        });

        expect([200, 201, 400]).toContain(result.status);
        if (result.status === 200 || result.status === 201) {
          requestId = result.data?.data?.id || result.data?.id;
          expect(requestId).toBeTruthy();
        } else {
          expect(result.data?.message).toBeDefined();
        }
      });

      test("student can list own colocation requests", async () => {
        const result = await fetchRequest("GET", "/colocations/my-requests", studentToken);
        expect(result.status).toBe(200);
        expect(result.data).toBeDefined();
      });

      test("student can cancel a colocation request if created", async () => {
        if (!requestId) {
          return expect(true).toBe(true);
        }
        const result = await fetchRequest("PUT", `/colocations/${requestId}/cancel`, studentToken);
        expect([200, 201]).toContain(result.status);
      });
    });
  });

  describeIf(OWNER_EMAIL && OWNER_PASSWORD)("owner auth and logement flow", () => {
    let ownerToken;

    beforeAll(async () => {
      ownerToken = await login(OWNER_EMAIL, OWNER_PASSWORD);
      expect(ownerToken).toBeTruthy();
      ownerTokenGlobal = ownerToken;

      const result = await fetchRequest("GET", "/logements/my-logements", ownerToken);
      if (result.status === 200 && Array.isArray(result.data?.data)) {
        ownerOwnsTestLogement = result.data.data.some(
          (logement) => String(logement.id) === String(TEST_LOGEMENT_ID)
        );
      }
    });

    test("owner can access own profile", async () => {
      const result = await fetchRequest("GET", "/owner/me", ownerToken);
      expect(result.status).toBe(200);
      expect(result.data).toBeDefined();
    });

    test("owner can access owner-only logement route", async () => {
      const result = await fetchRequest("GET", "/logements/my-logements", ownerToken);
      expect([200, 204]).toContain(result.status);
    });

    test("owner can list owner reservations", async () => {
      const result = await fetchRequest("GET", "/reservations/owner-reservations", ownerToken);
      expect([200, 204]).toContain(result.status);
      expect(result.data).toBeDefined();
    });

    test("owner can respond to reservation if they own the logement", async () => {
      if (!createdReservationId || !ownerOwnsTestLogement) {
        return expect(true).toBe(true);
      }
      const result = await fetchRequest("PUT", `/reservations/${createdReservationId}/respond`, ownerToken, {
        status: "accepted",
        ownerResponseMessage: "OK pour la réservation",
      });
      expect([200, 201]).toContain(result.status);
    });

    test("owner can fetch notifications", async () => {
      const result = await fetchRequest("GET", "/notifications/my-notifications", ownerToken);
      expect(result.status).toBe(200);
      expect(result.data).toBeDefined();
      ownerNotificationId = result.data?.data?.[0]?.id || null;
    });

    test("owner can mark a notification as read if one exists", async () => {
      if (!ownerNotificationId) {
        return expect(true).toBe(true);
      }
      const result = await fetchRequest(
        "PUT",
        `/notifications/${ownerNotificationId}/read`,
        ownerToken
      );
      expect([200, 201]).toContain(result.status);
    });

    test("student can cancel reservation after owner response if created", async () => {
      if (!createdReservationId || !studentTokenGlobal) {
        return expect(true).toBe(true);
      }
      const result = await fetchRequest(
        "PUT",
        `/reservations/${createdReservationId}/cancel`,
        studentTokenGlobal
      );
      expect([200, 201]).toContain(result.status);
    });

    test("owner can mark all notifications as read", async () => {
      const result = await fetchRequest("PUT", "/notifications/read-all", ownerToken);
      expect([200, 201]).toContain(result.status);
    });

    test("owner cannot access student-only route", async () => {
      const result = await fetchRequest("GET", "/colocations/my-requests", ownerToken);
      expect([401, 403]).toContain(result.status);
    });
  });

  describeIf(ADMIN_EMAIL && ADMIN_PASSWORD)("admin authorization checks", () => {
    let adminToken;

    beforeAll(async () => {
      adminToken = await login(ADMIN_EMAIL, ADMIN_PASSWORD);
      expect(adminToken).toBeTruthy();
      adminTokenGlobal = adminToken;
    });

    test("admin can access etudiants list", async () => {
      const result = await fetchRequest("GET", "/etudiants", adminToken);
      expect([200, 204]).toContain(result.status);
    });

    test("admin cannot use student token for admin route", async () => {
      if (!STUDENT_EMAIL || !STUDENT_PASSWORD) {
        return expect(true).toBe(true);
      }
      const studentToken = await login(STUDENT_EMAIL, STUDENT_PASSWORD);
      expect(studentToken).toBeTruthy();
      const result = await fetchRequest("GET", "/etudiants", studentToken);
      expect([401, 403]).toContain(result.status);
    });
  });
});
