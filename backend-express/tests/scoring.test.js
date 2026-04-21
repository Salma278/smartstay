"use strict";

const { scoreHousing, scoreRoommate } = require("../src/utils/scoring");

describe("scoring", () => {
  test("scores housing with high relevance on matching criteria", () => {
    const property = {
      rent_monthly: 350,
      housing_type: "studio",
      available_from: "2026-05-01",
      latitude: 36.18,
      longitude: 8.70,
    };
    const criteria = {
      maxBudget: 400,
      housingType: "studio",
      availableFrom: "2026-05-15",
      maxDistanceKm: 5,
    };
    const studentProfile = {
      university_latitude: 36.19,
      university_longitude: 8.71,
    };

    const result = scoreHousing(property, criteria, studentProfile);
    expect(result.score).toBeGreaterThanOrEqual(80);
  });

  test("scores roommate compatibility", () => {
    const candidate = {
      budget_max: 450,
      smoking: false,
      cleanliness_level: "high",
      schedule_type: "mixed",
    };
    const criteria = {
      maxBudget: 500,
      smokingPreference: false,
      cleanlinessLevel: "high",
      schedule: "mixed",
    };
    const result = scoreRoommate(candidate, criteria, { budget_max: 500 });
    expect(result.score).toBeGreaterThanOrEqual(75);
  });
});
