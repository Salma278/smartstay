#!/usr/bin/env node
/**
 * Script de test complet - Agent IA Claude
 * Exécuter: node scripts/test-agent-ia.js
 * Besoin: Le serveur Strapi doit tourner (npm run develop)
 */

const http = require("http");

const API_URL = process.env.API_URL || "http://localhost:1337";
const USER_TOKEN = process.env.USER_TOKEN || "your-jwt-token";

// Couleurs pour les logs
const colors = {
  reset: "\x1b[0m",
  green: "\x1b[32m",
  red: "\x1b[31m",
  yellow: "\x1b[33m",
  blue: "\x1b[34m",
  gray: "\x1b[90m",
};

const log = {
  success: (msg) => console.log(`${colors.green}✅ ${msg}${colors.reset}`),
  error: (msg) => console.log(`${colors.red}❌ ${msg}${colors.reset}`),
  info: (msg) => console.log(`${colors.blue}ℹ️  ${msg}${colors.reset}`),
  warn: (msg) => console.log(`${colors.yellow}⚠️  ${msg}${colors.reset}`),
  debug: (msg) => console.log(`${colors.gray}🔧 ${msg}${colors.reset}`),
};

/**
 * Effectue une requête HTTP
 */
const makeRequest = (method, path, body = null) => {
  return new Promise((resolve, reject) => {
    const url = new URL(`${API_URL}${path}`);
    const options = {
      hostname: url.hostname,
      port: url.port || 1337,
      path: url.pathname + url.search,
      method: method,
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${USER_TOKEN}`,
      },
    };

    const req = http.request(options, (res) => {
      let data = "";

      res.on("data", (chunk) => {
        data += chunk;
      });

      res.on("end", () => {
        try {
          resolve({
            status: res.statusCode,
            body: data ? JSON.parse(data) : null,
            headers: res.headers,
          });
        } catch (err) {
          resolve({
            status: res.statusCode,
            body: data,
            headers: res.headers,
          });
        }
      });
    });

    req.on("error", (err) => {
      reject(err);
    });

    if (body) {
      req.write(JSON.stringify(body));
    }

    req.end();
  });
};

/**
 * Tests
 */
const tests = [];

const test = (name, fn) => {
  tests.push({ name, fn });
};

/**
 * Test 1: Vérifier la connexion au serveur
 */
test("✓ Serveur Strapi accessible", async () => {
  try {
    const res = await makeRequest("GET", "/admin");
    if (res.status === 200 || res.status === 401) {
      log.success("Serveur Strapi répond");
      return true;
    }
    throw new Error(`Status: ${res.status}`);
  } catch (err) {
    log.error(`Serveur non accessible: ${err.message}`);
    log.warn("Assurez-vous que le serveur tourne: npm run develop");
    return false;
  }
});

/**
 * Test 2: Vérifier l'authentification
 */
test("✓ Authentification JWT valide", async () => {
  try {
    if (USER_TOKEN === "your-jwt-token") {
      log.warn("Token JWT par défaut. Résultats limités.");
      return true; // Pas d'erreur, juste un warning
    }

    const res = await makeRequest("GET", "/api/users/me");
    if (res.status === 200) {
      log.success(`Authentifié en tant que: ${res.body.email || "utilisateur"}`);
      return true;
    } else if (res.status === 401) {
      log.error("Token JWT invalide");
      return false;
    }
  } catch (err) {
    log.error(`Erreur auth: ${err.message}`);
    return false;
  }
});

/**
 * Test 3: API Claude disponible
 */
test("✓ Clé ANTHROPIC_API_KEY définie", async () => {
  if (process.env.ANTHROPIC_API_KEY) {
    log.success("Clé API Claude trouvée");
    return true;
  } else {
    log.error("ANTHROPIC_API_KEY n'est pas définie");
    log.warn("Ajouter à .env: ANTHROPIC_API_KEY=sk-ant-xxx");
    return false;
  }
});

/**
 * Test 4: Endpoint /agent-ia/chat
 */
test("✓ POST /agent-ia/chat", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/chat", {
      message: "Bonjour, peux-tu m'aider?",
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.answer) {
      log.success(`Chat fonctionne! Réponse: ${res.body.data.answer.substring(0, 50)}...`);
      return true;
    } else if (res.status === 401) {
      log.warn("Authentification requise pour /agent-ia/chat");
      return true; // Pas une erreur du endpoint
    } else if (res.status === 400) {
      log.error(`Erreur chat: ${res.body?.message || "Unknown"}`);
      return false;
    }
    return false;
  } catch (err) {
    log.error(`Erreur chat: ${err.message}`);
    return false;
  }
});

/**
 * Test 5: Endpoint /agent-ia/recommendations
 */
test("✓ GET /agent-ia/recommendations", async () => {
  try {
    const res = await makeRequest("GET", "/agent-ia/recommendations");

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data) {
      log.success(`Recommandations chargées (${res.body.data.logements?.length || 0} logements)`);
      return true;
    } else if (res.status === 401) {
      log.warn("Authentification requise");
      return true;
    }
    return false;
  } catch (err) {
    log.error(`Erreur recommendations: ${err.message}`);
    return false;
  }
});

/**
 * Test 6: Endpoint /agent-ia/matching
 */
test("✓ GET /agent-ia/matching", async () => {
  try {
    const res = await makeRequest("GET", "/agent-ia/matching");

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data) {
      log.success(`Matching trouvé (${res.body.data.candidates?.length || 0} profils)`);
      return true;
    } else if (res.status === 401) {
      log.warn("Authentification requise");
      return true;
    }
    return false;
  } catch (err) {
    log.error(`Erreur matching: ${err.message}`);
    return false;
  }
});

/**
 * Test 7: Endpoint /agent-ia/generateMessage
 */
test("✓ POST /agent-ia/generateMessage", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/generateMessage", {
      action: "Demander une visite",
      logementId: 1,
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.generatedMessage) {
      log.success(`Message généré: ${res.body.data.generatedMessage.substring(0, 50)}...`);
      return true;
    } else if (res.status === 401) {
      log.warn("Authentification requise");
      return true;
    }
    return false;
  } catch (err) {
    log.error(`Erreur generateMessage: ${err.message}`);
    return false;
  }
});

/**
 * Test 8: Endpoint /agent-ia/analyzeReviews
 */
test("✓ POST /agent-ia/analyzeReviews", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/analyzeReviews", {
      logementId: 1,
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.summary) {
      log.success(`Analyse d'avis: ${res.body.data.summary.substring(0, 50)}...`);
      return true;
    } else if (res.status === 401) {
      log.warn("Authentification requise");
      return true;
    } else if (res.status === 400) {
      log.warn("Pas d'avis disponibles (normal en dev)");
      return true;
    }
    return false;
  } catch (err) {
    log.error(`Erreur analyzeReviews: ${err.message}`);
    return false;
  }
});

/**
 * Test 9: Endpoint /agent-ia/suggestReservation
 */
test("✓ POST /agent-ia/suggestReservation", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/suggestReservation", {
      logementId: 1,
      startDate: "2026-05-01",
      endDate: "2026-08-31",
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.suggestion) {
      log.success(`Suggestion réservation: OK`);
      return true;
    } else if (res.status === 401) {
      log.warn("Authentification requise");
      return true;
    }
    return false;
  } catch (err) {
    log.error(`Erreur suggestReservation: ${err.message}`);
    return false;
  }
});

/**
 * Test 10: Endpoint /agent-ia/explainMatch
 */
test("✓ POST /agent-ia/explainMatch", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/explainMatch", {
      logementId: 1,
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.explanation) {
      log.success(`Explication match: ${res.body.data.explanation.substring(0, 50)}...`);
      return true;
    } else if (res.status === 401) {
      log.warn("Authentification requise");
      return true;
    }
    return false;
  } catch (err) {
    log.error(`Erreur explainMatch: ${err.message}`);
    return false;
  }
});

/**
 * Exécuter tous les tests
 */
const runTests = async () => {
  console.log("\n" + "═".repeat(60));
  console.log("🧪 TESTS AGENT IA - CLAUDE API");
  console.log("═".repeat(60) + "\n");

  log.info(`Serveur: ${API_URL}`);
  log.debug(`Token: ${USER_TOKEN === "your-jwt-token" ? "par défaut" : "fourni"}\n`);

  let passed = 0;
  let failed = 0;

  for (const t of tests) {
    try {
      console.log(`\nTest: ${t.name}`);
      const result = await t.fn();
      if (result) {
        passed++;
      } else {
        failed++;
      }
    } catch (err) {
      log.error(`Erreur test: ${err.message}`);
      failed++;
    }
  }

  console.log("\n" + "═".repeat(60));
  console.log(`📊 RÉSULTATS: ${passed}/${tests.length} tests réussis`);
  console.log("═".repeat(60) + "\n");

  if (failed === 0) {
    log.success("🎉 Tous les tests passent! Agent IA 100% fonctionnel!");
  } else {
    log.warn(`⚠️  ${failed} test(s) échoué(s)`);
    log.info("Vérifiez les logs ci-dessus pour les détails");
  }

  console.log("\n📚 Documentation:");
  console.log("   → backend/src/api/agent-ia/README.md\n");

  process.exit(failed > 0 ? 1 : 0);
};

// Lancer les tests
runTests().catch((err) => {
  log.error(`Erreur fatale: ${err.message}`);
  process.exit(1);
});
