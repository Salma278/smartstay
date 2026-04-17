#!/usr/bin/env node
const fs = require("fs");
const path = require("path");
const BASE_URL = process.env.BACKEND_URL || "http://localhost:1337";

const studentCredentials = {
  email: process.env.STUDENT_EMAIL,
  password: process.env.STUDENT_PASSWORD,
};

const ownerCredentials = {
  email: process.env.OWNER_EMAIL,
  password: process.env.OWNER_PASSWORD,
};

const adminCredentials = {
  email: process.env.ADMIN_EMAIL,
  password: process.env.ADMIN_PASSWORD,
};

const registerPayload = process.env.TEST_REGISTER_EMAIL
  ? {
      email: process.env.TEST_REGISTER_EMAIL,
      password: process.env.TEST_REGISTER_PASSWORD || "Password123!",
      username: process.env.TEST_REGISTER_USERNAME || undefined,
      nom: process.env.TEST_REGISTER_NOM || "Test",
      prenom: process.env.TEST_REGISTER_PRENOM || "Student",
    }
  : null;

const sampleIds = {
  id: process.env.TEST_ID || "1",
  receiverId: process.env.TEST_RECEIVER_ID || "2",
  logementId: process.env.TEST_LOGEMENT_ID || "1",
  reviewId: process.env.TEST_REVIEW_ID || "1",
  notificationId: process.env.TEST_NOTIFICATION_ID || "1",
  conversationId: process.env.TEST_CONVERSATION_ID || "1",
  reservationId: process.env.TEST_RESERVATION_ID || "1",
  favoriteId: process.env.TEST_FAVORITE_ID || "1",
  ownerId: process.env.TEST_OWNER_ID || "1",
};

const uploadFilePath = process.env.TEST_UPLOAD_FILE_PATH || process.env.TEST_LOGEMENT_IMAGE_PATH || process.env.TEST_ATTACHMENT_FILE_PATH || null;
const logementCreateData = {
  title: process.env.TEST_LOGEMENT_TITLE || "Test logement",
  location: process.env.TEST_LOGEMENT_LOCATION || "Paris",
  price: process.env.TEST_LOGEMENT_PRICE || 250,
  rooms: process.env.TEST_LOGEMENT_ROOMS || 1,
  latitude: process.env.TEST_LOGEMENT_LATITUDE || 48.8566,
  longitude: process.env.TEST_LOGEMENT_LONGITUDE || 2.3522,
};

const routes = [
  { name: "Etudiant register", method: "POST", path: "/etudiant/register", auth: "none", body: registerPayload, enabled: !!registerPayload },
  { name: "Etudiant login", method: "POST", path: "/etudiant/login", auth: "none", body: studentCredentials.email && studentCredentials.password ? { email: studentCredentials.email, password: studentCredentials.password } : null, enabled: !!studentCredentials.email && !!studentCredentials.password },
  { name: "Auth login", method: "POST", path: "/auth/login", auth: "none", body: studentCredentials.email && studentCredentials.password ? { identifier: studentCredentials.email, password: studentCredentials.password } : null, enabled: !!studentCredentials.email && !!studentCredentials.password },
  { name: "Auth forgot password", method: "POST", path: "/auth/forgot-password", auth: "none", body: studentCredentials.email || process.env.TEST_REGISTER_EMAIL ? { email: studentCredentials.email || process.env.TEST_REGISTER_EMAIL } : null, enabled: !!(studentCredentials.email || process.env.TEST_REGISTER_EMAIL) },
  { name: "Auth change password", method: "POST", path: "/auth/change-password", auth: "any", body: { oldPassword: process.env.TEST_OLD_PASSWORD || "Password123!", newPassword: process.env.TEST_NEW_PASSWORD || "Password123!" } },
  { name: "Auth me", method: "GET", path: "/auth/me", auth: "any" },
  { name: "Auth update profile", method: "PUT", path: "/auth/profile", auth: "any", body: { phone: "+33123456789" } },
  { name: "Profile me", method: "GET", path: "/profile/me", auth: "any" },
  { name: "Profile update me", method: "PUT", path: "/profile/me", auth: "any", body: { address: "Rue de Test" } },
  { name: "Etudiants list", method: "GET", path: "/etudiants", auth: "any" },
  { name: "Etudiant detail", method: "GET", path: "/etudiants/:id", auth: "any" },
  { name: "Etudiant create", method: "POST", path: "/etudiants", auth: "any", body: { nom: "Test", prenom: "Student" } },
  { name: "Etudiant update", method: "PUT", path: "/etudiants/:id", auth: "any", body: { address: "Update Rue" } },
  { name: "Etudiant delete", method: "DELETE", path: "/etudiants/:id", auth: "any" },
  { name: "AI chat", method: "POST", path: "/ai/chat", auth: "student", body: { message: "Bonjour" } },
  { name: "AI history", method: "GET", path: "/ai/history", auth: "student" },
  { name: "AI suggest logements", method: "GET", path: "/ai/suggest-logements", auth: "student" },
  { name: "AI suggest colocations", method: "GET", path: "/ai/suggest-colocations", auth: "student" },
  { name: "Colocations create request", method: "POST", path: "/colocations", auth: "student", body: { receiverId: sampleIds.receiverId } },
  { name: "Colocations my requests", method: "GET", path: "/colocations/my-requests", auth: "student" },
  { name: "Colocations received requests", method: "GET", path: "/colocations/received-requests", auth: "student" },
  { name: "Colocations respond", method: "PUT", path: "/colocations/:id/respond", auth: "student", body: { status: "accepted" } },
  { name: "Colocations cancel", method: "PUT", path: "/colocations/:id/cancel", auth: "student" },
  { name: "Colocations matches", method: "GET", path: "/colocations/matches", auth: "student" },
  { name: "Reviews my reviews", method: "GET", path: "/reviews/my-reviews", auth: "student" },
  { name: "Reviews create", method: "POST", path: "/reviews", auth: "student", body: { logement: sampleIds.logementId, rating: 4, comment: "Test review" } },
  { name: "Reviews update", method: "PUT", path: "/reviews/:id", auth: "student", body: { rating: 5 } },
  { name: "Reviews delete", method: "DELETE", path: "/reviews/:id", auth: "student" },
  { name: "Reviews list", method: "GET", path: "/reviews", auth: "none" },
  { name: "Review detail", method: "GET", path: "/reviews/:id", auth: "none" },
  { name: "Favorites my favorites", method: "GET", path: "/favorites/my-favorites", auth: "student" },
  { name: "Favorites create", method: "POST", path: "/favorites", auth: "student", body: { logement: sampleIds.logementId } },
  { name: "Favorites delete", method: "DELETE", path: "/favorites/:id", auth: "student" },
  { name: "Favorites delete by logement", method: "DELETE", path: "/favorites/logement/:logementId", auth: "student" },
  { name: "Favorites admin list", method: "GET", path: "/favorites", auth: "admin" },
  { name: "Favorites admin detail", method: "GET", path: "/favorites/:id", auth: "admin" },
  { name: "Matching students", method: "GET", path: "/matching/students", auth: "student" },
  { name: "Matching logements", method: "GET", path: "/matching/logements", auth: "student" },
  { name: "Conversations create/get", method: "POST", path: "/conversations", auth: "any", body: { receiverId: sampleIds.receiverId } },
  { name: "My conversations", method: "GET", path: "/conversations/my-conversations", auth: "any" },
  { name: "Conversation messages", method: "GET", path: "/conversations/:id/messages", auth: "any" },
  { name: "Send message", method: "POST", path: "/conversations/:id/messages", auth: "any", body: { message: "Hello" } },
  { name: "Reservations create", method: "POST", path: "/reservations", auth: "student", body: { logement: sampleIds.logementId } },
  { name: "Reservations my reservations", method: "GET", path: "/reservations/my-reservations", auth: "student" },
  { name: "Owner reservations", method: "GET", path: "/reservations/owner-reservations", auth: "owner" },
  { name: "Reservation respond", method: "PUT", path: "/reservations/:id/respond", auth: "owner", body: { status: "accepted" } },
  { name: "Reservation cancel", method: "PUT", path: "/reservations/:id/cancel", auth: "student" },
  { name: "Notifications my notifications", method: "GET", path: "/notifications/my-notifications", auth: "any" },
  { name: "Notification read", method: "PUT", path: "/notifications/:id/read", auth: "any" },
  { name: "Notification read-all", method: "PUT", path: "/notifications/read-all", auth: "any" },
  { name: "Logements public list", method: "GET", path: "/logements", auth: "none" },
  { name: "Logement public detail", method: "GET", path: "/logements/:id", auth: "none" },
  { name: "Logements owner list", method: "GET", path: "/logements/my-logements", auth: "owner" },
  { name: "Logement update", method: "PUT", path: "/logements/:id", auth: "owner", body: { title: "Updated logement", price: 300 } },
  { name: "Logement delete", method: "DELETE", path: "/logements/:id", auth: "owner" },
  { name: "Logement delete image", method: "DELETE", path: "/logements/:id/images/:imageId", auth: "owner" },
  { name: "Owners list", method: "GET", path: "/owners", auth: "admin" },
  { name: "Owner login", method: "POST", path: "/owner/login", auth: "none", body: ownerCredentials.email && ownerCredentials.password ? { identifier: ownerCredentials.email, password: ownerCredentials.password } : null, enabled: !!ownerCredentials.email && !!ownerCredentials.password },
  { name: "Owner me", method: "GET", path: "/owner/me", auth: "owner" },
  { name: "Owner update me", method: "PUT", path: "/owner/me", auth: "owner", body: { address: "Rue du Propriétaire" } },
  { name: "Etudiant upload photo", method: "POST", path: "/etudiant/me/photo", auth: "student", upload: true, uploadField: "photo" },
  { name: "Owner upload photo", method: "PUT", path: "/owner/me/photo", auth: "owner", upload: true, uploadField: "main_image" },
  { name: "Logement create with image", method: "POST", path: "/logements", auth: "owner", upload: true, uploadField: "images", body: logementCreateData },
  { name: "Logement replace image", method: "PUT", path: "/logements/:id/images/:imageId", auth: "owner", upload: true, uploadField: "images" },
  { name: "Conversation send attachment", method: "POST", path: "/conversations/:id/messages", auth: "any", upload: true, uploadField: "attachment", body: { message: "Hello with file" } },
];

function replacePlaceholders(path) {
  return path.replace(/:([a-zA-Z]+)/g, (_, key) => sampleIds[key] || "1");
}

function buildFormData(body = {}, fileField) {
  const form = new FormData();

  if (fileField && uploadFilePath && fs.existsSync(uploadFilePath)) {
    form.append(fileField, fs.createReadStream(uploadFilePath), {
      filename: uploadFilePath.split(/[/\\]/).pop(),
    });
  }

  if (body && typeof body === "object") {
    Object.entries(body).forEach(([key, value]) => {
      if (value === undefined || value === null) return;
      form.append(key, typeof value === "object" ? JSON.stringify(value) : String(value));
    });
  }

  return form;
}

function formatPostmanUrl(pathTemplate) {
  return pathTemplate
    .split("/")
    .filter(Boolean)
    .map((part) => (part.startsWith(":") ? `{{${part.slice(1)}}}` : part));
}

function createPostmanBody(route) {
  if (!route.body && !route.upload) {
    return undefined;
  }

  if (route.upload) {
    const formdata = [];
    if (route.uploadField) {
      formdata.push({
        key: route.uploadField,
        type: "file",
        src: "<local-file-path>",
      });
    }

    if (route.body && typeof route.body === "object") {
      Object.entries(route.body).forEach(([key, value]) => {
        if (value === undefined || value === null) return;
        formdata.push({
          key,
          value: typeof value === "object" ? JSON.stringify(value) : String(value),
          type: "text",
        });
      });
    }

    return {
      mode: "formdata",
      formdata,
    };
  }

  return {
    mode: "raw",
    raw: JSON.stringify(route.body || {}, null, 2),
    options: {
      raw: {
        language: "json",
      },
    },
  };
}

function buildPostmanRequest(route) {
  const urlPath = formatPostmanUrl(route.path);
  const headers = [];
  if (route.auth !== "none") {
    headers.push({ key: "Authorization", value: route.auth === "owner" ? "Bearer {{owner_token}}" : route.auth === "admin" ? "Bearer {{admin_token}}" : "Bearer {{student_token}}", description: "Bearer token for authenticated routes" });
  }
  if (!route.upload && route.body) {
    headers.push({ key: "Content-Type", value: "application/json" });
  }

  return {
    name: route.name,
    request: {
      method: route.method,
      header: headers,
      body: createPostmanBody(route),
      url: {
        raw: `{{base_url}}/api/${urlPath.join("/")}`,
        host: ["{{base_url}}"],
        path: ["api", ...urlPath],
      },
    },
  };
}

function generatePostmanCollection() {
  const collection = {
    info: {
      name: "SmartStay Backend Routes",
      schema: "https://schema.getpostman.com/json/collection/v2.1.0/collection.json",
      description: "Collection de tests pour les routes backend SmartStay.",
    },
    item: routes.map(buildPostmanRequest),
    variable: [
      { key: "base_url", value: "http://localhost:1337", type: "string" },
      { key: "student_token", value: "", type: "string" },
      { key: "owner_token", value: "", type: "string" },
      { key: "admin_token", value: "", type: "string" },
      { key: "id", value: "1", type: "string" },
      { key: "receiverId", value: "2", type: "string" },
      { key: "logementId", value: "1", type: "string" },
      { key: "reviewId", value: "1", type: "string" },
      { key: "notificationId", value: "1", type: "string" },
      { key: "conversationId", value: "1", type: "string" },
      { key: "reservationId", value: "1", type: "string" },
      { key: "favoriteId", value: "1", type: "string" },
      { key: "imageId", value: "1", type: "string" },
    ],
  };

  const outputDir = path.join(__dirname, "..", "postman");
  if (!fs.existsSync(outputDir)) {
    fs.mkdirSync(outputDir, { recursive: true });
  }

  const outputPath = path.join(outputDir, "SmartStayBackendRoutes.postman_collection.json");
  fs.writeFileSync(outputPath, JSON.stringify(collection, null, 2));
  console.log(`Postman collection generated at ${outputPath}`);
}

function getTokenForRoute(auth) {
  if (auth === "none") return null;
  if (auth === "student") return global.studentToken;
  if (auth === "owner") return global.ownerToken;
  if (auth === "admin") return global.adminToken;
  if (auth === "any") return global.studentToken || global.ownerToken || global.adminToken || null;
  return null;
}

async function request(method, path, token, body, upload = false, uploadField = null) {
  const headers = {};
  if (token) {
    headers["Authorization"] = `Bearer ${token}`;
  }

  const apiPath = path.startsWith("/api") ? path : `/api${path}`;
  const url = `${BASE_URL}${apiPath}`;
  const options = { method, headers };

  if (method !== "GET" && body !== undefined) {
    if (upload) {
      const formData = buildFormData(body, uploadField);
      options.body = formData;
    } else {
      headers["Content-Type"] = "application/json";
      options.body = JSON.stringify(body);
    }
  }

  const res = await fetch(url, options);
  const text = await res.text();
  let data;
  try {
    data = text ? JSON.parse(text) : null;
  } catch (err) {
    data = text;
  }

  return { status: res.status, statusText: res.statusText, data };
}

async function loginUser(email, password) {
  if (!email || !password) return null;

  const body = { identifier: email, password };
  const result = await request("POST", "/auth/login", null, body);
  if (result.status === 200 && result.data?.jwt) {
    return result.data.jwt;
  }
  if (result.status !== 200) {
    console.warn(`Login failed for ${email}: ${result.status} ${result.statusText}`);
  }
  return null;
}

const runMode = process.argv.includes("--student-only")
  ? "student"
  : process.argv.includes("--owner-only")
  ? "owner"
  : process.argv.includes("--admin-only")
  ? "admin"
  : process.argv.includes("--owner-and-student")
  ? "owner-and-student"
  : process.argv.includes("--all")
  ? "all"
  : null;

async function run() {
  if (process.argv.includes("--generate-postman")) {
    generatePostmanCollection();
    return;
  }

  console.log(`Backend route tester running against ${BASE_URL}`);
  if (runMode) {
    console.log(`Running in ${runMode} mode`);
  }

  const creds = [];
  if (studentCredentials.email && studentCredentials.password) creds.push({ role: "student", ...studentCredentials });
  if (ownerCredentials.email && ownerCredentials.password) creds.push({ role: "owner", ...ownerCredentials });
  if (adminCredentials.email && adminCredentials.password) creds.push({ role: "admin", ...adminCredentials });

  global.studentToken = null;
  global.ownerToken = null;
  global.adminToken = null;

  for (const cred of creds) {
    const token = await loginUser(cred.email, cred.password);
    if (token) {
      if (cred.role === "student") global.studentToken = token;
      if (cred.role === "owner") global.ownerToken = token;
      if (cred.role === "admin") global.adminToken = token;
      console.log(`✔ ${cred.role} login succeeded`);
    }
  }

  if (registerPayload) {
    console.log("Testing etudiant register endpoint...");
    const result = await request("POST", "/etudiant/register", null, registerPayload);
    console.log(`- /etudiant/register -> ${result.status} ${result.statusText}`);
    console.log(result.data);

    if (!global.studentToken && result.status === 200 && registerPayload.email && registerPayload.password) {
      const newToken = await loginUser(registerPayload.email, registerPayload.password);
      if (newToken) {
        global.studentToken = newToken;
        console.log("✔ student login succeeded after registration");
      }
    }
  }

  console.log("\nStarting route smoke tests:\n");
  for (const route of routes) {
    const path = replacePlaceholders(route.path);
    const token = getTokenForRoute(route.auth);

    if (runMode) {
      if (runMode === "student" && !["none", "any", "student"].includes(route.auth)) {
        console.log(`- ${route.name} [${route.method} ${path}] skipped in student-only mode.`);
        continue;
      }
      if (runMode === "owner" && !["none", "any", "owner"].includes(route.auth)) {
        console.log(`- ${route.name} [${route.method} ${path}] skipped in owner-only mode.`);
        continue;
      }
      if (runMode === "admin" && !["none", "any", "admin"].includes(route.auth)) {
        console.log(`- ${route.name} [${route.method} ${path}] skipped in admin-only mode.`);
        continue;
      }
      if (runMode === "owner-and-student" && !["none", "any", "owner", "student"].includes(route.auth)) {
        console.log(`- ${route.name} [${route.method} ${path}] skipped in owner-and-student mode.`);
        continue;
      }
      if (runMode === "all" && !["none", "any", "owner", "student", "admin"].includes(route.auth)) {
        console.log(`- ${route.name} [${route.method} ${path}] skipped in all mode.`);
        continue;
      }
    }

    if (route.enabled === false) {
      console.log(`- ${route.name} [${route.method} ${path}] skipped because required environment variables are not configured.`);
      continue;
    }

    if (route.auth !== "none" && !token) {
      console.log(`- ${route.name} [${route.method} ${path}] requires ${route.auth} token; skipping authenticated call.`);
      continue;
    }

    if (route.upload && !uploadFilePath) {
      console.log(`- ${route.name} [${route.method} ${path}] requires TEST_UPLOAD_FILE_PATH; skipping upload call.`);
      continue;
    }

    try {
      const response = await request(
        route.method,
        path,
        token,
        route.body,
        route.upload,
        route.uploadField
      );
      console.log(`- ${route.name} [${route.method} ${path}] -> ${response.status} ${response.statusText}`);
      const data = typeof response.data === "object" ? JSON.stringify(response.data) : response.data;
      console.log(`  → ${data}`);

      if (["owner", "admin"].includes(route.auth) && route.method === "GET" && global.studentToken) {
        const studentCheck = await request(route.method, path, global.studentToken, null, route.upload, route.uploadField);
        const studentData = typeof studentCheck.data === "object" ? JSON.stringify(studentCheck.data) : studentCheck.data;
        console.log(`  [student-token access check] -> ${studentCheck.status} ${studentCheck.statusText}`);
        console.log(`    → ${studentData}`);
        if (studentCheck.status >= 200 && studentCheck.status < 300) {
          console.warn(`    ⚠️ Student token unexpectedly accessed ${route.name}`);
        }
      }

      if (route.path === "/etudiant/login" && response.data?.etudiant?.id) {
        sampleIds.id = String(response.data.etudiant.id);
      }
      if (route.path === "/owner/login" && response.data?.owner?.id) {
        sampleIds.ownerId = String(response.data.owner.id);
      }
      if (route.path === "/auth/login" && response.data?.jwt) {
        global.studentToken = response.data.jwt;
      }
      if (route.path === "/etudiant/login" && response.data?.jwt) {
        global.studentToken = response.data.jwt;
      }
    } catch (error) {
      console.error(`- ${route.name} [${route.method} ${path}] error:`, error);
    }
  }
}

run().catch((err) => {
  console.error("Route tester failed:", err);
  process.exit(1);
});
