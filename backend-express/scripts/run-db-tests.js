"use strict";

process.env.RUN_DB_TESTS = "true";

const jest = require("jest");

jest.run(["--runInBand", "tests/integration/db.e2e.test.js"]);
