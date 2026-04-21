"use strict";

const { parseUserIntent } = require("../src/modules/ai/ai.intent");

describe("ai.intent", () => {
  test("extracts housing intent and budget", () => {
    const parsed = parseUserIntent("Je cherche un studio à moins de 400 dinars près de l'ISI Kef");
    expect(parsed.intent).toBe("recommend_housing");
    expect(parsed.criteria.maxBudget).toBe(400);
    expect(parsed.criteria.housingType).toBe("studio");
    expect(parsed.criteria.city).toBe("Le Kef");
  });

  test("extracts roommate intent and smoking preference", () => {
    const parsed = parseUserIntent("Trouve-moi une colocation avec des filles calmes et non fumeuses");
    expect(parsed.intent).toBe("recommend_roommates");
    expect(parsed.criteria.smokingPreference).toBe(false);
    expect(parsed.criteria.preferredGender).toBe("female");
  });
});
