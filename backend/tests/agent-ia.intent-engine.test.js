"use strict";

const {
  parseUserQuery,
  strictFilterProperties,
  scoreProperty,
  matchRoommate,
} = require("../src/api/agent-ia/services/intent-engine");

describe("agent-ia intent engine", () => {
  test("parseUserQuery extracts type, city, budget and options", () => {
    const parsed = parseUserQuery("Je veux un appartement meublé à Tunis max 600");

    expect(parsed.type).toBe("appartement");
    expect(parsed.ville).toBe("tunis");
    expect(parsed.budget).toBe(600);
    expect(parsed.options).toContain("meublé");
  });

  test("strictFilterProperties enforces exact type/city/budget", () => {
    const properties = [
      { id: 1, details: "studio", city: "Tunis", price: 300, title: "Studio 1" },
      { id: 2, details: "appartement", city: "Tunis", price: 550, title: "Appart 1" },
      { id: 3, details: "appartement", city: "Sfax", price: 500, title: "Appart 2" },
      { id: 4, details: "appartement", city: "Tunis", price: 700, title: "Appart 3" },
    ];

    const parsed = parseUserQuery("appartement à Tunis max 600");
    const filtered = strictFilterProperties(properties, parsed);

    expect(filtered.map((p) => p.id)).toEqual([2]);
  });

  test("scoreProperty rewards budget/type/location consistency", () => {
    const parsed = parseUserQuery("studio à kef max 400");
    const property = {
      details: "studio",
      city: "Kef",
      price: 300,
      campusDistanceKm: 2,
      availableNow: true,
      title: "Studio Kef",
    };

    const result = scoreProperty(property, parsed);
    expect(result.score).toBeGreaterThanOrEqual(70);
    expect(result.reasons).toEqual(
      expect.arrayContaining(["dans ton budget", "correspond au type demandé", "dans la ville demandée"])
    );
  });

  test("matchRoommate computes compatibility score", () => {
    const userPrefs = {
      budget: 500,
      ville: "tunis",
      preferredGender: "female",
      nonSmoker: true,
      cleanliness: "high",
    };

    const candidate = {
      budget: 480,
      location: "Tunis centre",
      gender: "female",
      smoking: false,
      cleanliness: "high",
    };

    const result = matchRoommate(userPrefs, candidate);
    expect(result.compatibilityScore).toBeGreaterThanOrEqual(75);
    expect(result.reasons.length).toBeGreaterThan(0);
  });
});

