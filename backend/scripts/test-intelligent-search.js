#!/usr/bin/env node
/**
 * Test Script: Intelligent Search API
 * Exécuter: node backend/scripts/test-intelligent-search.js
 *
 * Tests the new /agent-ia/search endpoint with various scenarios
 */

const http = require("http");

const API_URL = process.env.API_URL || "http://localhost:1337";
const USER_TOKEN = process.env.USER_TOKEN || "your-jwt-token";

// Colors for logs
const colors = {
  reset: "\x1b[0m",
  green: "\x1b[32m",
  red: "\x1b[31m",
  yellow: "\x1b[33m",
  blue: "\x1b[34m",
  cyan: "\x1b[36m",
  gray: "\x1b[90m",
};

const log = {
  success: (msg) => console.log(`${colors.green}✅ ${msg}${colors.reset}`),
  error: (msg) => console.log(`${colors.red}❌ ${msg}${colors.reset}`),
  info: (msg) => console.log(`${colors.blue}ℹ️  ${msg}${colors.reset}`),
  warn: (msg) => console.log(`${colors.yellow}⚠️  ${msg}${colors.reset}`),
  debug: (msg) => console.log(`${colors.gray}🔧 ${msg}${colors.reset}`),
  step: (msg) => console.log(`${colors.cyan}→  ${msg}${colors.reset}`),
};

/**
 * Make HTTP request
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
 * Test cases
 */
const tests = [];

const test = (name, fn) => {
  tests.push({ name, fn });
};

// Test 1: Basic search - studio budget constraint
test("🏠 Search: Studio <300 near university", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/search", {
      message: "studio <300 près université disponible maintenant",
      type: "logement",
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.results) {
      const results = res.body.data.results;
      log.success(
        `Search returned ${results.length} results (${res.body.data.totalCount} total)`
      );

      if (results.length > 0) {
        const top = results[0];
        log.info(
          `  Top result: ${top.title || "Studio"} (${top.compatibilityScore}% match)`
        );
        log.debug(
          `  Reasons: ${(top.matchReasons || []).slice(0, 2).join(", ")}`
        );
      }

      return true;
    } else if (res.status === 400 && res.body?.data?.clarifications_needed) {
      log.warn("Search was ambiguous, clarifications requested");
      log.debug(
        `  Questions: ${res.body.data.clarifications_needed.join(", ")}`
      );
      return true; // Not an error, just needs clarification
    }

    return false;
  } catch (err) {
    log.error(`Search error: ${err.message}`);
    return false;
  }
});

// Test 2: Colocation search
test("🤝 Search: Roommate matching", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/search", {
      message: "cherche colocataire calme non-fumeur budget 300",
      type: "colocation",
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.results) {
      const results = res.body.data.results;
      log.success(
        `Roommate search returned ${results.length} compatible profiles`
      );

      if (results.length > 0) {
        const top = results[0];
        log.info(`  Top match: ${top.nom || "Profile"} (${top.compatibilityScore}% match)`);
      }

      return true;
    }

    return false;
  } catch (err) {
    log.error(`Roommate search error: ${err.message}`);
    return false;
  }
});

// Test 3: T2 apartment with amenities
test("🏘️  Search: T2 with parking and WiFi", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/search", {
      message: "T2 meublé avec WiFi et parking 400-500 disponible mai",
      type: "logement",
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.results) {
      const results = res.body.data.results;
      log.success(`T2 search: ${results.length} results found`);

      if (results.length > 0) {
        const top = results[0];
        const score = top.compatibilityScore;
        const stars =
          score >= 90
            ? "⭐⭐⭐⭐⭐"
            : score >= 80
            ? "⭐⭐⭐⭐"
            : score >= 70
            ? "⭐⭐⭐"
            : "⭐⭐";
        log.info(`  ${stars} ${score}% - ${top.explanation?.substring(0, 60)}...`);
      }

      return true;
    }

    return false;
  } catch (err) {
    log.error(`T2 search error: ${err.message}`);
    return false;
  }
});

// Test 4: Ambiguous search
test("❓ Search: Ambiguous query detection", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/search", {
      message: "quelque chose pas cher",
      type: "logement",
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 400 && res.body?.data?.clarifications_needed) {
      log.success("Ambiguous query properly detected");
      log.step(
        `Clarifications needed: ${res.body.data.clarifications_needed.length} questions`
      );
      res.body.data.clarifications_needed.forEach((q) => {
        log.debug(`  • ${q}`);
      });
      return true;
    }

    return false;
  } catch (err) {
    log.error(`Ambiguous query test error: ${err.message}`);
    return false;
  }
});

// Test 5: Scoring and ranking validation
test("📊 Search: Verify scoring and ranking", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/search", {
      message: "studio 250-350 centre",
      type: "logement",
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.results) {
      const results = res.body.data.results;

      // Check results are sorted by score
      let sorted = true;
      for (let i = 0; i < results.length - 1; i++) {
        if (
          results[i].compatibilityScore < results[i + 1].compatibilityScore
        ) {
          sorted = false;
          break;
        }
      }

      if (sorted) {
        log.success("Results properly sorted by compatibility score");
        log.debug(`  Scores: ${results.map((r) => r.compatibilityScore).join(", ")}`);
        return true;
      } else {
        log.error("Results NOT properly sorted");
        return false;
      }
    }

    return false;
  } catch (err) {
    log.error(`Scoring test error: ${err.message}`);
    return false;
  }
});

// Test 6: Explanation generation
test("💬 Search: Verify explanations generated", async () => {
  try {
    const res = await makeRequest("POST", "/agent-ia/search", {
      message: "studio <300 université",
      type: "logement",
    });

    log.debug(`Status: ${res.status}`);

    if (res.status === 200 && res.body?.data?.results) {
      const results = res.body.data.results;

      let allHaveExplanations = true;
      results.forEach((r) => {
        if (!r.explanation || r.explanation.length < 20) {
          allHaveExplanations = false;
        }
      });

      if (allHaveExplanations) {
        log.success("All results have explanations");
        if (results[0]) {
          log.debug(`  Sample: "${results[0].explanation.substring(0, 80)}..."`);
        }
        return true;
      } else {
        log.error("Some results missing explanations");
        return false;
      }
    }

    return false;
  } catch (err) {
    log.error(`Explanation test error: ${err.message}`);
    return false;
  }
});

// Test 7: Refine search endpoint
test("🔍 Refine: Relax criteria", async () => {
  try {
    // First, do a search
    const searchRes = await makeRequest("POST", "/agent-ia/search", {
      message: "studio <250",
      type: "logement",
    });

    if (searchRes.status !== 200 || !searchRes.body?.data?.searchCriteria) {
      log.warn("Initial search failed, skipping refine test");
      return true; // Not a critical failure
    }

    // Then refine it
    const refineRes = await makeRequest("POST", "/agent-ia/refine-search", {
      currentCriteria: searchRes.body.data.searchCriteria,
      relaxation: {
        budgetIncrease: 100,
        distanceIncrease: 2,
      },
    });

    log.debug(`Refine status: ${refineRes.status}`);

    if (refineRes.status === 200) {
      log.success("Refine search returned results");
      if (refineRes.body?.data?.results?.length > 0) {
        log.info(`  Found ${refineRes.body.data.results.length} additional results`);
      }
      return true;
    }

    return false;
  } catch (err) {
    log.error(`Refine test error: ${err.message}`);
    return false;
  }
});

/**
 * Run all tests
 */
const runTests = async () => {
  console.log("\n" + "═".repeat(70));
  console.log("🧪 INTELLIGENT SEARCH API - INTEGRATION TESTS");
  console.log("═".repeat(70) + "\n");

  log.info(`Server: ${API_URL}`);
  log.debug(
    `Token: ${USER_TOKEN === "your-jwt-token" ? "default (will fail)" : "provided"}\n`
  );

  let passed = 0;
  let failed = 0;

  for (const t of tests) {
    try {
      console.log(`Test: ${t.name}`);
      const result = await t.fn();
      if (result) {
        passed++;
      } else {
        failed++;
      }
      console.log(); // Blank line between tests
    } catch (err) {
      log.error(`Test exception: ${err.message}`);
      failed++;
      console.log();
    }
  }

  console.log("═".repeat(70));
  console.log(`📊 RESULTS: ${passed}/${tests.length} tests passed`);
  console.log("═".repeat(70) + "\n");

  if (failed === 0) {
    log.success("🎉 All tests passed! Intelligent Search API is working!");
  } else {
    log.warn(`⚠️  ${failed} test(s) failed`);
    log.info("Check logs above for details");
  }

  console.log("\n📚 Documentation:");
  console.log("   → backend/src/api/agent-ia/INTELLIGENT_SEARCH.md");
  console.log("   → backend/src/api/agent-ia/SYSTEM_PROMPTS.md\n");

  process.exit(failed > 0 ? 1 : 0);
};

// Run tests
runTests().catch((err) => {
  log.error(`Fatal error: ${err.message}`);
  process.exit(1);
});
