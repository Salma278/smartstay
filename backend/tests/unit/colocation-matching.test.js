const colocationService = require("../../src/api/colocation/services/colocation");

describe("colocation gender compatibility", () => {
  const { normalizeGenderPreference, isGenderCompatible } = colocationService.__test;
  const { computeMatchScore } = colocationService.__test;

  test("normalizes gender labels", () => {
    expect(normalizeGenderPreference("Femme")).toBe("femme");
    expect(normalizeGenderPreference("homme")).toBe("homme");
    expect(normalizeGenderPreference("Mixte")).toBe("mixte");
  });

  test("mixte user preference is compatible with any candidate", () => {
    expect(
      isGenderCompatible({
        userPreferredGender: "Mixte",
        candidatePreferredGender: "female",
        candidateGender: "male",
      })
    ).toBe(true);
    expect(
      isGenderCompatible({
        userPreferredGender: "Mixte",
        candidatePreferredGender: "male",
        candidateGender: "female",
      })
    ).toBe(true);
  });

  test("candidate mixte preference is compatible", () => {
    expect(
      isGenderCompatible({
        userPreferredGender: "Femme",
        candidatePreferredGender: "Mixte",
        candidateGender: "male",
      })
    ).toBe(true);
  });

  test("non-compatible gender returns false", () => {
    expect(
      isGenderCompatible({
        userPreferredGender: "Femme",
        candidatePreferredGender: "Homme",
        candidateGender: "Homme",
      })
    ).toBe(false);
  });

  test("score changes when gender compatibility changes", () => {
    const base = {
      sameCity: true,
      closeBudget: true,
      sameType: true,
      sameSmoker: true,
      sameLifestyle: true,
    };
    const withGender = computeMatchScore({ ...base, genderCompatible: true });
    const withoutGender = computeMatchScore({ ...base, genderCompatible: false });
    expect(withGender - withoutGender).toBe(15);
  });
});
