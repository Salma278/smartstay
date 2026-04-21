"use strict";

const { parseQuery } = require("../src/modules/ai/parser");
const {
  recommendProperties,
  compareTwoProperties,
  analyzeListing,
} = require("../src/modules/ai/recommendation");

describe("ai.recommendation", () => {
  test("strict filtering never returns properties outside requested city/type/budget", () => {
    const properties = [
      {
        id: 1,
        title: "Studio Tunis Centre",
        city: "Tunis",
        housing_type: "studio",
        rent_monthly: 480,
        description: "studio meuble proche universite",
        available_now: true,
      },
      {
        id: 2,
        title: "Studio Le Kef",
        city: "Le Kef",
        housing_type: "studio",
        rent_monthly: 350,
        description: "studio calme",
        available_now: true,
      },
      {
        id: 3,
        title: "Appartement Tunis",
        city: "Tunis",
        housing_type: "apartment",
        rent_monthly: 450,
        description: "appartement spacieux",
        available_now: true,
      },
      {
        id: 4,
        title: "Studio Italie",
        city: "Italie",
        housing_type: "studio",
        rent_monthly: 300,
        description: "studio hors Tunisie",
        available_now: true,
      },
      {
        id: 5,
        title: "Studio Tunis Cher",
        city: "Tunis",
        housing_type: "studio",
        rent_monthly: 900,
        description: "hors budget",
        available_now: true,
      },
    ];

    const query = "Je veux un studio à Tunis max 500 dt";
    const { parsed, results } = recommendProperties(properties, query, {
      knownCities: ["Tunis", "Le Kef", "Italie"],
      strict: true,
      limit: 10,
    });

    expect(parsed.city).toBe("Tunis");
    expect(parsed.type).toBe("studio");
    expect(parsed.budgetMax).toBe(500);
    expect(results.length).toBeGreaterThan(0);

    for (const item of results) {
      expect(item.city).toBe("Tunis");
      expect(item.housing_type).toBe("studio");
      expect(item.rent_monthly).toBeLessThanOrEqual(500);
    }
  });

  test("comparison returns explainable winner with different scores when properties differ", () => {
    const parsed = parseQuery("compare studio tunis max 500");
    const propertyA = {
      id: 10,
      title: "Studio Tunis 1",
      city: "Tunis",
      housing_type: "studio",
      rent_monthly: 420,
      near_university_km: 1.2,
      description: "meuble wifi",
      available_now: true,
    };
    const propertyB = {
      id: 11,
      title: "Studio Tunis 2",
      city: "Tunis",
      housing_type: "studio",
      rent_monthly: 650,
      near_university_km: 7.8,
      description: "non meuble",
      available_now: false,
    };

    const result = compareTwoProperties(propertyA, propertyB, parsed);

    expect(result.left.score).not.toBe(result.right.score);
    expect(["A", "B"]).toContain(result.winner.side);
    expect(result.reasons.length).toBeGreaterThan(0);
  });

  test("analyzeListing returns fiable / a_verifier / suspect based on risk signals", () => {
    const reliable = analyzeListing({
      id: 21,
      city: "Tunis",
      address: "Tunis centre, avenue Habib Bourguiba",
      rent_monthly: 520,
      description: "Appartement propre, bien entretenu, proche transport et universite.",
    });
    expect(reliable.status).toBe("fiable");

    const toVerify = analyzeListing({
      id: 22,
      city: "Sfax",
      address: "",
      rent_monthly: 480,
      description: "Logement correct pour etudiants, contacter pour details.",
    });
    expect(toVerify.status).toBe("a_verifier");

    const suspicious = analyzeListing({
      id: 23,
      city: "",
      address: "",
      rent_monthly: 60,
      description: "top",
    });
    expect(suspicious.status).toBe("suspect");
  });
});
