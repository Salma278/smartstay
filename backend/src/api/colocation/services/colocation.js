"use strict";

let geminiClient = null;

const COLOCATION_POPULATE = {
  requester: {
    populate: ["user", "photo"],
  },
  receiver: {
    populate: ["user", "photo"],
  },
  logement: {
    populate: ["images", "owner"],
  },
};

const getEtudiantByUserId = async (userId) => {
  const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { user: Number(userId) },
    populate: ["user", "photo"],
  });

  if (!etudiant) {
    throw new Error("Profil étudiant introuvable");
  }

  return etudiant;
};

const getColocationById = async (id) => {
  const colocation = await strapi.db.query("api::colocation.colocation").findOne({
    where: { id: Number(id) },
    populate: COLOCATION_POPULATE,
  });

  if (!colocation) {
    throw new Error("Demande de colocation introuvable");
  }

  return colocation;
};

const removeAccents = (str) => {
  if (!str) return str;
  return String(str)
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase();
};

const normalizeBudget = (value) => {
  if (value === undefined || value === null || value === "") return null;
  
  // Handle string values like "2 DT", "2dt", "2 dt", etc.
  if (typeof value === "string") {
    const cleaned = String(value)
      .trim()
      .toLowerCase()
      .replace(/\s*dt\s*$/i, "")
      .replace(/\s*dinars?\s*$/i, "")
      .replace(/\s*tnd\s*$/i, "")
      .trim();
    const parsed = Number(cleaned);
    return Number.isFinite(parsed) && parsed > 0 ? parsed : null;
  }
  
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : null;
};

const parsePreferenceText = (value = "") => {
  const text = normalizeText(value);
  if (!text) return {};
  
  // Parse smoking preference - more comprehensive
  let smoker = null;
  if (text.includes("non fumeur") || text.includes("nonfumeur") || text.includes("no smoking")) {
    smoker = false;
  } else if (text.includes("fumeur") && !text.includes("non fumeur")) {
    smoker = true;
  }
  
  return {
    lifestyle: text.includes("calme")
      ? "calme"
      : text.includes("sociable")
      ? "sociable"
      : text.includes("fetard")
      ? "fetard"
      : null,
    gender: text.includes("femme") || text.includes("fille")
      ? "femme"
      : text.includes("homme") || text.includes("gars")
      ? "homme"
      : text.includes("mixte") || text.includes("any")
      ? "mixte"
      : null,
    logementType: text.includes("studio")
      ? "studio"
      : text.includes("appartement")
      ? "appartement"
      : text.includes("chambre")
      ? "chambre"
      : text.includes("colocation") || text.includes("coloc")
      ? "colocation"
      : null,
    smoker,
  };
};

const normalizeText = (value) => removeAccents(String(value || "").trim());

const inferLifestyleFromBlob = (...values) => {
  const blob = normalizeText(values.filter(Boolean).join(" "));
  if (!blob) return null;
  if (
    blob.includes("calme") ||
    blob.includes("quiet") ||
    blob.includes("tranquille")
  ) {
    return "calme";
  }
  if (blob.includes("sociable") || blob.includes("social")) {
    return "sociable";
  }
  if (
    blob.includes("fetard") ||
    blob.includes("fêtard") ||
    blob.includes("party")
  ) {
    return "fetard";
  }
  return null;
};

const inferGenderPreferenceFromBlob = (...values) => {
  const blob = normalizeText(values.filter(Boolean).join(" "));
  if (!blob) return null;
  if (
    blob.includes("femme") ||
    blob.includes("female") ||
    blob.includes("fille")
  ) {
    return "femme";
  }
  if (
    blob.includes("homme") ||
    blob.includes("male") ||
    blob.includes("gars")
  ) {
    return "homme";
  }
  if (
    blob.includes("mixte") ||
    blob.includes("any") ||
    blob.includes("peu importe")
  ) {
    return "mixte";
  }
  return null;
};

const inferSmokerFromBlob = (...values) => {
  const blob = normalizeText(values.filter(Boolean).join(" "));
  if (!blob) return null;
  if (
    blob.includes("non fumeur") ||
    blob.includes("non-fumeur") ||
    blob.includes("nonfumeur") ||
    blob.includes("smoke free") ||
    blob.includes("no smoking") ||
    blob.includes("fumeur: non") ||
    blob.includes("smoker: no")
  ) {
    return false;
  }
  if (
    blob.includes("fumeur") ||
    blob.includes("smoker") ||
    blob.includes("fumeur: oui") ||
    blob.includes("smoker: yes")
  ) {
    return true;
  }
  return null;
};

const formatLifestyle = (value) => {
  const normalized = normalizeText(value);
  if (normalized === "sociable") return "Sociable";
  if (normalized === "fetard") return "Fetard";
  return "Calme";
};

const formatGender = (value) => {
  const normalized = normalizeText(value);
  if (normalized === "male") return "Homme";
  if (normalized === "female") return "Femme";
  return "Mixte";
};

const normalizeGenderPreference = (value) => {
  const normalized = normalizeText(value);
  if (["female", "femme", "woman"].includes(normalized)) return "femme";
  if (["male", "homme", "man"].includes(normalized)) return "homme";
  if (["mixed", "mixte", "any", "all"].includes(normalized)) return "mixte";
  return null;
};

const isGenderCompatible = ({
  userPreferredGender,
  candidatePreferredGender,
  candidateGender,
}) => {
  const userPref = normalizeGenderPreference(userPreferredGender);
  const candidatePref = normalizeGenderPreference(candidatePreferredGender);
  const candidateActual = normalizeGenderPreference(candidateGender);

  if (userPref === "mixte") return true;
  if (candidatePref === "mixte") return true;
  if (!userPref) return false;

  if (candidateActual && candidateActual === userPref) return true;
  if (candidatePref && candidatePref === userPref) return true;
  return false;
};

const computeMatchScore = ({
  sameCity,
  closeBudget,
  sameSmoker,
  sameLifestyle,
  genderCompatible,
}) => {
  let score = 0;
  if (sameCity) score += 30;
  if (closeBudget) score += 25;
  if (sameLifestyle) score += 20;
  if (genderCompatible) score += 15;
  if (sameSmoker) score += 10;
  return Math.max(0, Math.min(100, score));
};

const getRatingPoints = (averageRatingRaw) => {
  const averageRating = Number(averageRatingRaw);
  if (!Number.isFinite(averageRating)) return 0;
  if (averageRating >= 4.5) return 10;
  if (averageRating >= 4.0) return 7;
  if (averageRating >= 3.0) return 3;
  return 0;
};

const buildPositiveFactors = ({
  sameCity,
  closeBudget,
  sameSmoker,
  sameLifestyle,
  genderCompatible,
  myCity,
  candidateCity,
  myBudget,
  candidateBudget,
  myLifestyle,
  candidateLifestyle,
}) => {
  const cityDetail =
    sameCity && String(candidateCity || "").trim()
      ? ` (${String(candidateCity || "").trim()})`
      : "";
  const budgetDetail =
    closeBudget &&
    Number.isFinite(Number(myBudget)) &&
    Number.isFinite(Number(candidateBudget))
      ? ` (${Number(myBudget)}dt vs ${Number(candidateBudget)}dt)`
      : "";
  const lifestyleDetail =
    sameLifestyle && String(candidateLifestyle || "").trim()
      ? ` (${String(candidateLifestyle || myLifestyle || "").trim()})`
      : "";

  return [
    {
      key: "city",
      label: `même ville${cityDetail}`,
      weight: 30,
      active: Boolean(sameCity),
    },
    {
      key: "budget",
      label: `budget proche${budgetDetail}`,
      weight: 25,
      active: Boolean(closeBudget),
    },
    {
      key: "lifestyle",
      label: `même lifestyle${lifestyleDetail}`,
      weight: 20,
      active: Boolean(sameLifestyle),
    },
    { key: "gender", label: "préférence genre compatible", weight: 15, active: Boolean(genderCompatible) },
    { key: "smoker", label: "préférence fumeur compatible", weight: 10, active: Boolean(sameSmoker) },
  ].filter((f) => f.active);
};

const selectTopFactors = (factors = [], max = 4) => {
  const ordered = [...factors].sort((a, b) => b.weight - a.weight);
  if (ordered.length <= max) return ordered;
  const top = ordered.slice(0, max);
  const hasGender = top.some((f) => f.key === "gender");
  const genderFactor = ordered.find((f) => f.key === "gender");
  if (!hasGender && genderFactor) {
    top[top.length - 1] = genderFactor;
  }
  return top;
};

const formatLogementType = (value) => {
  const normalized = normalizeText(value);
  if (normalized === "studio") return "Studio";
  if (normalized === "appartement") return "Appartement";
  if (normalized === "chambre") return "Chambre";
  return "Colocation";
};

const hasGoogleGeminiKey = () => Boolean(process.env.GOOGLE_API_KEY);
const shouldDebugMatching = () =>
  process.env.NODE_ENV !== "production" || String(process.env.AI_DEBUG || "") === "true";

const debugMatching = (payload = {}) => {
  if (!shouldDebugMatching()) return;
  strapi?.log?.info?.(
    JSON.stringify({
      scope: "colocation.matching",
      ...payload,
    })
  );
};

const safeMatchResponse = (message = null, matches = [], topMatch = null) => ({
  matches: Array.isArray(matches) ? matches : [],
  ...(topMatch ? { topMatch } : {}),
  ...(message ? { message } : {}),
});

const getGoogleGeminiClient = () => {
  if (!geminiClient) {
    const apiKey = process.env.GOOGLE_API_KEY;
    if (!apiKey) {
      throw new Error("GOOGLE_API_KEY n'est pas défini");
    }
    let GoogleGenerativeAI;
    try {
      ({ GoogleGenerativeAI } = require("@google/generative-ai"));
    } catch (error) {
      throw new Error("@google/generative-ai package manquant");
    }
    geminiClient = new GoogleGenerativeAI(apiKey);
  }
  return geminiClient;
};

const buildRuleBasedReason = ({
  score,
  sameCity,
  closeBudget,
  sameType,
  sameSmoker,
  sameLifestyle,
  genderCompatible,
}) => {
  const reasons = selectTopFactors(
    buildPositiveFactors({
      sameCity,
      closeBudget,
      sameType,
      sameSmoker,
      sameLifestyle,
      genderCompatible,
    }),
    5
  ).map((f) => f.label);
  
  if (!reasons.length) {
    return `Compatible avec toi à ${score}%: on peut ajuster quelques préférences pour améliorer le match.`;
  }
  
  return `Compatible avec toi à ${score}%: ${reasons.join(", ")}.`;
};

const getAdviceFromScore = (score, averageRatingRaw = null) => {
  const averageRating = Number(averageRatingRaw);
  const hasRating =
    averageRatingRaw !== null &&
    averageRatingRaw !== undefined &&
    Number.isFinite(averageRating);
  if (score >= 80) {
    if (hasRating && averageRating < 3.0) {
      return {
        adviceStatus: "caution",
        adviceText: "Match fort ✅, ama rating faible ⚠️",
      };
    }
    return {
      adviceStatus: "recommended",
      adviceText: "✅ Recommandé",
    };
  }

  if (score >= 50) {
    if (hasRating && averageRating >= 4.5) {
      return {
        adviceStatus: "caution",
        adviceText: "Score moyen 👌, rating fiable 👍",
      };
    }
    return {
      adviceStatus: "caution",
      adviceText: "À évaluer ⚠️",
    };
  }

  return {
    adviceStatus: "not_recommended",
    adviceText: "❌ À éviter",
  };
};

const getConfidenceFromScore = (scoreRaw) => {
  const score = Number(scoreRaw || 0);
  if (score >= 80) {
    return { confidenceStatus: "high", confidenceLabel: "🔥 Confiance élevée" };
  }
  if (score >= 60) {
    return { confidenceStatus: "medium", confidenceLabel: "👍 Confiance moyenne" };
  }
  return { confidenceStatus: "low", confidenceLabel: "⚠️ Confiance faible" };
};

const asComparableText = (value) => normalizeText(String(value || "").trim());

const computeWeightedCompatibility = ({
  sameCity,
  closeBudget,
  sameSmoker,
  sameLifestyle,
  genderCompatible,
  hasLifestyleData,
  hasGenderData,
  hasSmokerData,
}) => {
  // Strict formula requested by product:
  // city 30 + budget 25 + lifestyle 20 + gender 15 + smoker 10 = 100
  // Missing data does not renormalize; it simply contributes 0.
  const parts = [
    { key: "city", weight: 30, matched: Boolean(sameCity), available: true },
    { key: "budget", weight: 25, matched: Boolean(closeBudget), available: true },
    {
      key: "lifestyle",
      weight: 20,
      matched: Boolean(hasLifestyleData && sameLifestyle),
      available: Boolean(hasLifestyleData),
    },
    {
      key: "gender",
      weight: 15,
      matched: Boolean(hasGenderData && genderCompatible),
      available: Boolean(hasGenderData),
    },
    {
      key: "smoker",
      weight: 10,
      matched: Boolean(hasSmokerData && sameSmoker),
      available: Boolean(hasSmokerData),
    },
  ];

  const score = parts.reduce(
    (acc, p) => acc + (p.matched ? p.weight : 0),
    0
  );
  return { score: Math.max(0, Math.min(100, score)), parts };
};

const buildCriteriaLists = ({ parts, myCity, candidateCity, myBudget, candidateBudget }) => {
  const matchedCriteria = [];
  const missingCriteria = [];
  const push = (target, text) => {
    if (text && !target.includes(text)) target.push(text);
  };

  for (const part of parts) {
    if (!part.available) {
      if (part.key === "lifestyle") push(missingCriteria, "Style de vie à confirmer");
      if (part.key === "gender") push(missingCriteria, "Préférence genre à confirmer");
      if (part.key === "smoker") push(missingCriteria, "Préférence fumeur à confirmer");
      continue;
    }
    if (part.matched) {
      if (part.key === "city") push(matchedCriteria, `Même ville (${candidateCity || myCity || "-"})`);
      if (part.key === "budget") push(matchedCriteria, `Budget proche (${myBudget}dt vs ${candidateBudget}dt)`);
      if (part.key === "lifestyle") push(matchedCriteria, "Style de vie compatible");
      if (part.key === "gender") push(matchedCriteria, "Préférence genre compatible");
      if (part.key === "smoker") push(matchedCriteria, "Préférence fumeur compatible");
    } else {
      if (part.key === "city") push(missingCriteria, "Ville différente");
      if (part.key === "budget") push(missingCriteria, "Budget à ajuster");
      if (part.key === "lifestyle") push(missingCriteria, "Style de vie différent");
      if (part.key === "gender") push(missingCriteria, "Préférence genre différente");
      if (part.key === "smoker") push(missingCriteria, "Préférence fumeur différente");
    }
  }
  return { matchedCriteria, missingCriteria };
};

const generateGeminiReason = async ({
  user,
  candidate,
  score,
  fallbackReason,
  responseStyle = "french",
}) => {
  if (!hasGoogleGeminiKey()) {
    return fallbackReason;
  }

  try {
    const client = getGoogleGeminiClient();
    const model = client.getGenerativeModel({ model: "gemini-1.5-flash" });
    const styleInstruction =
      responseStyle === "tunisian_arabic"
        ? "Réponds en arabe tunisien (écriture arabe) uniquement."
        : responseStyle === "tunisian_latin"
        ? "Réponds en tunisien latin (Arabizi) uniquement."
        : "Réponds en français professionnel uniquement.";
    const prompt =
      `Tu es un assistant colocation SmartStay. ${styleInstruction} Une seule phrase claire et professionnelle.\n` +
      `Score compatibilite: ${score}%.\n` +
      `User: ${JSON.stringify(user)}\n` +
      `Candidate: ${JSON.stringify(candidate)}\n` +
      "Explique brièvement la cause principale (budget / ville / lifestyle / genre / fumeur).";

    const result = await model.generateContent({
      contents: [{ role: "user", parts: [{ text: prompt }] }],
      generationConfig: {
        temperature: 0.45,
        maxOutputTokens: 80,
        topP: 0.9,
      },
    });

    const text = result?.response?.text?.().trim();
    return text || fallbackReason;
  } catch (error) {
    strapi?.log?.warn?.("Gemini reason fallback active", error?.message || error);
    return fallbackReason;
  }
};

const calculateCompatibilityScore = (studentA, studentB) => {
  let score = 0;

  const budgetA = normalizeBudget(studentA.budget);
  const budgetB = normalizeBudget(studentB.budget);

  if (budgetA !== null && budgetB !== null && Math.abs(budgetA - budgetB) <= 200) {
    score += 25;
  }

  if (studentA.gender && studentB.gender && studentA.gender === studentB.gender) {
    score += 15;
  }

  if (studentA.duration && studentB.duration && studentA.duration === studentB.duration) {
    score += 20;
  }

  if (studentA.smoking === studentB.smoking) {
    score += 10;
  }

  if (studentA.pets === studentB.pets) {
    score += 10;
  }

  if (
    studentA.cleanliness &&
    studentB.cleanliness &&
    studentA.cleanliness === studentB.cleanliness
  ) {
    score += 20;
  }

  return score;
};

module.exports = {
  async matchColocation(userId, options = {}) {
    const currentUserId = Number(userId);
    const currentUser = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { id: currentUserId },
        select: ["id", "username"],
      });

    if (!currentUser) {
      strapi?.log?.warn?.(
        JSON.stringify({
          scope: "colocation.matching",
          stage: "current-user-null",
          userId: currentUserId,
        })
      );
      return safeMatchResponse("Utilisateur introuvable");
    }

    const currentStudent = await getEtudiantByUserId(currentUserId).catch(() => null);
    if (!currentStudent) {
      strapi?.log?.warn?.(
        JSON.stringify({
          scope: "colocation.matching",
          stage: "student-profile-null",
          userId: currentUserId,
        })
      );
    }

    const latestMyPost = await strapi.db
      .query("api::colocation-post.colocation-post")
      .findOne({
        where: { user: currentUserId },
        orderBy: { createdAt: "desc" },
      });

    let activePosts = await strapi.db
      .query("api::colocation-post.colocation-post")
      .findMany({
        where: {
          status: "active",
          user: { $ne: currentUserId },
        },
        populate: {
          user: {
            fields: ["id", "username"],
          },
          student: {
            fields: ["nom", "prenom", "gender"],
          },
        },
      });
    if (!Array.isArray(activePosts)) activePosts = [];
    if (activePosts.length === 0) {
      const fallbackStudents = await strapi.db.query("api::etudiant.etudiant").findMany({
        where: { user: { $ne: currentUserId } },
        populate: ["user"],
        limit: 30,
      });
      activePosts = (fallbackStudents || []).map((s) => ({
        id: `student-${s.id}`,
        user: { id: s.user?.id || 0, username: s.user?.username || "" },
        student: { nom: s.nom || "", prenom: s.prenom || "", gender: s.gender || null },
        city: s.address || s.preferredLocation || null,
        budget: s.budget ?? null,
        preferenceSmoker:
          typeof s.preferenceSmoker === "boolean" ? s.preferenceSmoker : null,
        preferenceLifestyle: s.preferenceLifestyle || null,
        logementType: s.preferenceLogementType || null,
        preferenceGender: s.preferenceGender || s.preferredGender || null,
      }));
    }
    const candidateUserIds = activePosts
      .map((post) => Number(post?.user?.id || post?.user || 0))
      .filter((id) => id > 0);
    let userReviews = [];
    if (candidateUserIds.length) {
      try {
        const reviewQuery = strapi.db.query("api::review.review");
        if (reviewQuery && typeof reviewQuery.findMany === "function") {
          userReviews = await reviewQuery.findMany({
            where: {
              reviewType: "user",
              reviewedUser: { $in: candidateUserIds },
            },
            select: ["id", "rating", "reviewedUser"],
          });
        }
      } catch (_) {
        userReviews = [];
      }
    }
    const ratingStatsByUserId = new Map();
    for (const review of userReviews || []) {
      const reviewedUserId = Number(review?.reviewedUser || 0);
      if (!reviewedUserId) continue;
      const ratingValue = Number(review?.rating);
      if (!Number.isFinite(ratingValue)) continue;
      const previous = ratingStatsByUserId.get(reviewedUserId) || {
        total: 0,
        count: 0,
      };
      previous.total += ratingValue;
      previous.count += 1;
      ratingStatsByUserId.set(reviewedUserId, previous);
    }

    const parsedTextPreferences = parsePreferenceText(currentStudent?.preferences);
    const myCity = normalizeText(currentStudent?.address || latestMyPost?.city);
    const myBudget = normalizeBudget(currentStudent?.budget ?? latestMyPost?.budget);
    const myLifestyle = normalizeText(
      currentStudent?.preferenceLifestyle ??
        currentStudent?.styleDeVie ??
        parsedTextPreferences.lifestyle ??
        inferLifestyleFromBlob(
          currentStudent?.preferences,
          latestMyPost?.preferences,
          latestMyPost?.description
        ) ??
        latestMyPost?.preferenceLifestyle ??
        latestMyPost?.styleDeVie
    );
    let mySmoker =
      currentStudent?.preferenceSmoker === true || currentStudent?.preferenceSmoker === false
        ? currentStudent.preferenceSmoker
        : parsedTextPreferences.smoker === true || parsedTextPreferences.smoker === false
        ? parsedTextPreferences.smoker
        : inferSmokerFromBlob(
            currentStudent?.fumeur,
            currentStudent?.smokingAllowed,
            currentStudent?.preferences,
            latestMyPost?.fumeur,
            latestMyPost?.smokingAllowed,
            latestMyPost?.rules,
            latestMyPost?.description
          );
    if (mySmoker !== true && mySmoker !== false) {
      mySmoker = latestMyPost?.preferenceSmoker;
    }
    const myLogementType = normalizeText(
      currentStudent?.preferenceLogementType ??
        parsedTextPreferences.logementType ??
        latestMyPost?.logementType
    );
    const myPreferredGender = normalizeGenderPreference(
      currentStudent?.preferenceGender ??
        currentStudent?.preferredGender ??
        currentStudent?.preferenceGenre ??
        inferGenderPreferenceFromBlob(
          currentStudent?.preferences,
          latestMyPost?.preferences,
          latestMyPost?.description
        ) ??
        latestMyPost?.preferenceGender ??
        latestMyPost?.preferenceGenre
    );
    if (shouldDebugMatching()) {
      console.log("USER GENDER:", {
        rawPreferenceGender: currentStudent?.preferenceGender,
        rawPreferredGender: currentStudent?.preferredGender,
        normalized: myPreferredGender,
      });
    }

    const hasRequiredCurrentData =
      Boolean(myCity) ||
      myBudget !== null ||
      Boolean(myLifestyle) ||
      typeof mySmoker === "boolean" ||
      Boolean(myPreferredGender);

    debugMatching({
      stage: "current-user-preferences",
      userId: currentUserId,
      preferences: {
        city: myCity,
        budget: myBudget,
        lifestyle: myLifestyle,
        logementType: myLogementType,
        smoker: mySmoker,
        preferredGender: myPreferredGender,
      },
      hasRequiredCurrentData: Boolean(hasRequiredCurrentData),
    });

    if (!hasRequiredCurrentData) {
      strapi?.log?.warn?.(
        JSON.stringify({
          scope: "colocation.matching",
          stage: "current-user-missing-fields",
          userId: currentUserId,
          missing: {
            city: !myCity,
            budget: myBudget === null,
            smoker: typeof mySmoker !== "boolean",
            lifestyle: !myLifestyle,
            logementType: !myLogementType,
          },
        })
      );
      return safeMatchResponse(
        "Donne au moins une préférence (ville, budget, lifestyle, genre ou fumeur) pour lancer la recherche."
      );
    }

    const hasStrongPreferenceContext =
      myBudget !== null ||
      Boolean(myLifestyle) ||
      Boolean(myPreferredGender) ||
      typeof mySmoker === "boolean";
    const minScoreThreshold = hasStrongPreferenceContext ? 35 : 30;

    const scored = activePosts
      .map((post) => {
        const candidateUserId = Number(post?.user?.id || post?.user || 0);
        
        // Read candidate data with fallback to student profile
        const candidateCity = normalizeText(
          post?.city || post?.student?.address || post?.student?.preferredLocation
        );
        
        // Parse budget - handle "2 DT" and similar formats
        let candidateBudget = normalizeBudget(post?.budget);
        if (candidateBudget === null && post?.student?.budget) {
          candidateBudget = normalizeBudget(post?.student?.budget);
        }
        
        // Parse smoker preference with fallback and more comprehensive parsing
        let candidateSmoker = post?.preferenceSmoker;
        if (candidateSmoker === null || candidateSmoker === undefined) {
          candidateSmoker = post?.student?.preferenceSmoker;
        }
        // Also check in preferences text field
        const candidatePreferencesText = parsePreferenceText(
          post?.student?.preferences || post?.preferences || ""
        );
        if (candidateSmoker === null || candidateSmoker === undefined) {
          candidateSmoker = candidatePreferencesText.smoker;
        }
        
        // Parse lifestyle with fallback
        let candidateLifestyle = normalizeText(
          post?.preferenceLifestyle ?? post?.styleDeVie ?? post?.lifestyle
        );
        if (!candidateLifestyle && candidatePreferencesText.lifestyle) {
          candidateLifestyle = normalizeText(candidatePreferencesText.lifestyle);
        }
        if (!candidateLifestyle && post?.student?.preferenceLifestyle) {
          candidateLifestyle = normalizeText(post?.student?.preferenceLifestyle);
        }
        if (!candidateLifestyle) {
          candidateLifestyle = inferLifestyleFromBlob(
            post?.student?.styleDeVie,
            post?.student?.lifestyle,
            post?.preferences,
            post?.description,
            post?.rules
          );
        }
        
        // Parse logement type with fallback
        const candidateLogementType = normalizeText(
          post?.logementType || post?.student?.preferenceLogementType
        );
        
        // Parse gender preference with fallback
        const candidatePreferredGender = normalizeGenderPreference(
          post?.preferenceGender ??
            post?.preferenceGenre ??
            post?.student?.preferenceGender ??
            post?.student?.preferenceGenre ??
            post?.student?.preferredGender ??
            inferGenderPreferenceFromBlob(
              post?.preferences,
              post?.description,
              post?.rules
            ) ??
            candidatePreferencesText.gender
        );
        
        // Parse candidate gender
        const candidateGender = normalizeGenderPreference(
          post?.student?.gender ?? post?.gender
        );
        if (candidateSmoker === null || candidateSmoker === undefined) {
          candidateSmoker = inferSmokerFromBlob(
            post?.fumeur,
            post?.smokingAllowed,
            post?.rules,
            post?.description,
            post?.preferences,
            post?.student?.fumeur,
            post?.student?.smokingAllowed,
            post?.student?.preferences
          );
        }
        
        const hasRequiredCandidateData =
          candidateUserId > 0 && candidateCity && candidateBudget !== null;

        debugMatching({
          stage: "candidate-preferences",
          userId: currentUserId,
          candidateUserId,
          preferences: {
            city: candidateCity || null,
            budget: candidateBudget,
            lifestyle: candidateLifestyle || null,
            logementType: candidateLogementType || null,
            smoker: candidateSmoker,
            preferredGender: candidatePreferredGender,
            gender: candidateGender,
          },
          hasRequiredCandidateData: Boolean(hasRequiredCandidateData),
        });

        if (!hasRequiredCandidateData || candidateUserId === currentUserId) {
          strapi?.log?.info?.(
            JSON.stringify({
              scope: "colocation.matching",
              stage: "candidate-skipped",
              userId: currentUserId,
              candidateUserId,
              reason:
                candidateUserId === currentUserId
                  ? "self-match"
                  : "missing-required-fields",
              missing:
                candidateUserId === currentUserId
                  ? {}
                  : {
                      city: !candidateCity,
                      budget: candidateBudget === null,
                      smoker: typeof candidateSmoker !== "boolean",
                      lifestyle: !candidateLifestyle,
                      logementType: !candidateLogementType,
                    },
            })
          );
          return null;
        }

        const sameCity = candidateCity === myCity;
        const budgetDelta = Math.abs(candidateBudget - myBudget);
        const closeBudget = budgetDelta <= 50;
        const sameType =
          myLogementType && candidateLogementType
            ? candidateLogementType === myLogementType
            : false;
        // Type logement is a soft filter only in this flow: never hard-block candidates.
        const sameSmoker =
          typeof mySmoker === "boolean" && typeof candidateSmoker === "boolean"
            ? candidateSmoker === mySmoker
            : false;
        const sameLifestyle =
          myLifestyle && candidateLifestyle ? candidateLifestyle === myLifestyle : false;
        const genderCompatible = isGenderCompatible({
          userPreferredGender: myPreferredGender,
          candidatePreferredGender,
          candidateGender,
        });
        const hasLifestyleData = Boolean(myLifestyle && candidateLifestyle);
        const hasGenderData = Boolean(myPreferredGender && (candidatePreferredGender || candidateGender));
        const hasSmokerData =
          typeof mySmoker === "boolean" && typeof candidateSmoker === "boolean";
        const ratingStats = ratingStatsByUserId.get(candidateUserId) || null;
        const reviewsCount = Number(ratingStats?.count || 0);
        const averageRating =
          reviewsCount > 0
            ? Number((Number(ratingStats.total || 0) / reviewsCount).toFixed(1))
            : null;
        
        // DEBUG LOGS
        const debugEnabled = shouldDebugMatching();
        if (shouldDebugMatching()) {
          console.log("GENDER COMPATIBLE:", genderCompatible);
        }
        if (!myPreferredGender || (!candidatePreferredGender && !candidateGender)) {
          strapi?.log?.warn?.(
            JSON.stringify({
              scope: "colocation.matching",
              stage: "gender-missing",
              userId: currentUserId,
              candidateUserId,
              myPreferredGender: myPreferredGender || null,
              candidatePreferredGender: candidatePreferredGender || null,
              candidateGender: candidateGender || null,
            })
          );
        }

        const weighted = computeWeightedCompatibility({
          sameCity,
          closeBudget,
          sameSmoker,
          sameLifestyle,
          genderCompatible,
          hasLifestyleData,
          hasGenderData,
          hasSmokerData,
        });
        const safeScore = weighted.score;
        const criteria = buildCriteriaLists({
          parts: weighted.parts,
          myCity,
          candidateCity,
          myBudget,
          candidateBudget,
        });
        
        // DEBUG: Log the final matching analysis
        if (debugEnabled) {
          console.log({
            userLifestyle: myLifestyle,
            propLifestyle: candidateLifestyle,
            userGender: myPreferredGender,
            propGender: candidatePreferredGender || candidateGender,
            userSmoker: mySmoker,
            propSmoker: candidateSmoker,
          });
          console.log("=== MATCHING ANALYSIS ===");
          console.log("USER:", { city: myCity, budget: myBudget, lifestyle: myLifestyle, smoker: mySmoker, preferredGender: myPreferredGender });
          console.log("CANDIDATE:", { city: candidateCity, budget: candidateBudget, lifestyle: candidateLifestyle, smoker: candidateSmoker, preferredGender: candidatePreferredGender });
          console.log("MATCH RESULTS:", { sameCity, closeBudget, sameType, sameSmoker, sameLifestyle, genderCompatible });
          console.log("SCORE CALCULATION:", {
            city: { match: sameCity, points: sameCity ? 30 : 0 },
            budget: { match: closeBudget, delta: budgetDelta, points: closeBudget ? 25 : 0 },
            lifestyle: { match: sameLifestyle, points: sameLifestyle ? 20 : 0 },
            gender: { match: genderCompatible, points: genderCompatible ? 15 : 0 },
            smoker: { match: sameSmoker, points: sameSmoker ? 10 : 0 },
            type: { filterOnly: true, match: sameType },
            finalScore: safeScore,
          });
        }
        const displayName =
          `${post?.student?.prenom || ""} ${post?.student?.nom || ""}`.trim() ||
          post?.name ||
          post?.user?.username ||
          "Etudiant";

        let fallbackReason = buildRuleBasedReason({
          score: safeScore,
          sameCity,
          closeBudget,
          sameSmoker,
          sameLifestyle,
          genderCompatible,
        });
        if (
          reviewsCount > 0 &&
          Number.isFinite(Number(averageRating)) &&
          Number(averageRating) >= 4
        ) {
          fallbackReason = `${fallbackReason.replace(/\.*\s*$/, "")}, rating fiable (${Number(
            averageRating
          ).toFixed(1)}/5).`;
        }
        const positiveFactors = selectTopFactors(
          buildPositiveFactors({
            sameCity,
            closeBudget,
            sameSmoker,
            sameLifestyle,
            genderCompatible,
            myCity,
            candidateCity,
            myBudget,
            candidateBudget,
            myLifestyle,
            candidateLifestyle,
          }),
          4
        );
        if (debugEnabled) {
          console.log("POSITIVE FACTORS:", {
            candidateUserId,
            factors: positiveFactors.map((f) => f.label),
          });
        }

        return {
          postId: Number(post.id),
          user: {
            id: candidateUserId,
            name: displayName,
            city: post?.city || "",
            budget: Number(post?.budget || 0),
            logementType: formatLogementType(post?.logementType),
            smoker: !!candidateSmoker,
            lifestyle: formatLifestyle(post?.preferenceLifestyle),
            preferredGender: formatGender(post?.preferenceGender),
            averageRating:
              averageRating !== null &&
              Number.isFinite(Number(averageRating)) &&
              Number(averageRating) > 0
                ? Number(averageRating)
                : null,
            reviewsCount,
          },
          score: safeScore,
          fallbackReason,
          genderCompatible,
          matchedCriteria: criteria.matchedCriteria,
          missingCriteria: criteria.missingCriteria,
          positiveFactors,
          averageRating:
            averageRating !== null &&
            Number.isFinite(Number(averageRating)) &&
            Number(averageRating) > 0
              ? Number(averageRating)
              : null,
          reviewsCount,
        };
      })
      .filter(Boolean)
      .filter((item) => item.score >= minScoreThreshold)
      .sort((a, b) => b.score - a.score)
      .slice(0, 5);

    const enriched = await Promise.all(
      scored.map(async (item) => {
        const reasonRaw = await generateGeminiReason({
          user: {
            city: myCity || "",
            budget: myBudget,
            logementType: formatLogementType(myLogementType),
            smoker: mySmoker,
            lifestyle: formatLifestyle(myLifestyle),
          },
          candidate: item.user,
          score: item.score,
          fallbackReason: item.fallbackReason,
          responseStyle: options?.responseStyle || "french",
        });
        const reason =
          item.genderCompatible &&
          !/genre compatible|gender compatible|preference genre/i.test(String(reasonRaw || ""))
            ? `${String(reasonRaw || "").replace(/\.*\s*$/, "")}, préférence genre compatible.`
            : reasonRaw;
        const reasonWithRating =
          Number(item.reviewsCount || 0) > 0 &&
          Number.isFinite(Number(item.averageRating)) &&
          Number(item.averageRating) >= 4 &&
          !/rating fiable/i.test(String(reason || ""))
            ? `${String(reason || "").replace(/\.*\s*$/, "")}, rating fiable (${Number(
                item.averageRating
              ).toFixed(1)}/5).`
            : reason;
        const { adviceStatus, adviceText } = getAdviceFromScore(
          item.score,
          item.averageRating
        );
        const { confidenceStatus, confidenceLabel } = getConfidenceFromScore(item.score);

        return {
          postId: item.postId,
          userId: item.user.id,
          name: item.user.name,
          city: item.user.city,
          budget: item.user.budget,
          logementType: item.user.logementType,
          smoker: item.user.smoker,
          lifestyle: item.user.lifestyle,
          user: item.user,
          score: item.score,
          reason: reasonWithRating,
          roommateMatchScore: item.score,
          matchedCriteria: Array.isArray(item.matchedCriteria) ? item.matchedCriteria : [],
          missingCriteria: Array.isArray(item.missingCriteria) ? item.missingCriteria : [],
          positiveFactors: item.positiveFactors,
          averageRating:
            Number.isFinite(Number(item.averageRating)) && Number(item.averageRating) > 0
              ? Number(item.averageRating)
              : null,
          reviewsCount: Number.isFinite(Number(item.reviewsCount))
            ? Number(item.reviewsCount)
            : 0,
          adviceStatus,
          adviceText,
          confidenceStatus,
          confidenceLabel,
        };
      })
    );

    const top = Array.isArray(enriched) && enriched.length > 0 ? enriched[0] : null;
    const topMatch = top
      ? {
          userId: Number(top.userId || 0),
          name: top.name || "Etudiant",
          score: Number(top.score || 0),
          reason: top.reason || top.fallbackReason || "",
          adviceStatus: top.adviceStatus || "not_recommended",
          adviceText: top.adviceText || "❌ À éviter",
          confidenceStatus: top.confidenceStatus || "low",
          confidenceLabel: top.confidenceLabel || "⚠️ Confiance faible",
        }
      : null;

    return safeMatchResponse(null, enriched, topMatch);
  },

  async createRequest(userId, data) {
    const requester = await getEtudiantByUserId(userId);

    if (!data?.receiverId) {
      throw new Error("receiverId est requis");
    }

    if (Number(data.receiverId) === Number(requester.id)) {
      throw new Error("Vous ne pouvez pas vous envoyer une demande à vous-même");
    }

    const receiver = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: Number(data.receiverId) },
      populate: ["user", "photo"],
    });

    if (!receiver) {
      throw new Error("Étudiant destinataire introuvable");
    }

    const existing = await strapi.db.query("api::colocation.colocation").findOne({
      where: {
        requester: requester.id,
        receiver: receiver.id,
        status: "pending",
      },
    });

    if (existing) {
      throw new Error("Une demande en attente existe déjà");
    }

    const score = calculateCompatibilityScore(requester, receiver);

    return await strapi.entityService.create("api::colocation.colocation", {
      data: {
        requester: requester.id,
        receiver: receiver.id,
        logement: data?.logementId ? Number(data.logementId) : null,
        message: data?.message || null,
        budgetMin: normalizeBudget(data?.budgetMin),
        budgetMax: normalizeBudget(data?.budgetMax),
        duration: data?.duration || requester.duration || null,
        preferredGender: data?.preferredGender || "any",
        smokingAccepted:
          data?.smokingAccepted !== undefined ? !!data.smokingAccepted : false,
        petsAccepted:
          data?.petsAccepted !== undefined ? !!data.petsAccepted : false,
        cleanlinessPreference: data?.cleanlinessPreference || null,
        compatibilityScore: score,
        status: "pending",
      },
      populate: COLOCATION_POPULATE,
    });
  },

  async getMyRequests(userId) {
    const requester = await getEtudiantByUserId(userId);

    return await strapi.db.query("api::colocation.colocation").findMany({
      where: { requester: requester.id },
      populate: COLOCATION_POPULATE,
      orderBy: { id: "desc" },
    });
  },

  async getReceivedRequests(userId) {
    const receiver = await getEtudiantByUserId(userId);

    return await strapi.db.query("api::colocation.colocation").findMany({
      where: { receiver: receiver.id },
      populate: COLOCATION_POPULATE,
      orderBy: { id: "desc" },
    });
  },

  async respondToRequest(userId, requestId, data) {
    const receiver = await getEtudiantByUserId(userId);
    const colocation = await getColocationById(requestId);

    if (Number(colocation.receiver.id) !== Number(receiver.id)) {
      throw new Error("Vous ne pouvez pas répondre à cette demande");
    }

    if (!["accepted", "rejected"].includes(data?.status)) {
      throw new Error("Le statut doit être accepted ou rejected");
    }

    return await strapi.entityService.update(
      "api::colocation.colocation",
      Number(requestId),
      {
        data: {
          status: data.status,
        },
        populate: COLOCATION_POPULATE,
      }
    );
  },

  async cancelRequest(userId, requestId) {
    const requester = await getEtudiantByUserId(userId);
    const colocation = await getColocationById(requestId);

    if (Number(colocation.requester.id) !== Number(requester.id)) {
      throw new Error("Vous ne pouvez pas annuler cette demande");
    }

    return await strapi.entityService.update(
      "api::colocation.colocation",
      Number(requestId),
      {
        data: {
          status: "cancelled",
        },
        populate: COLOCATION_POPULATE,
      }
    );
  },

  async findMatches(userId) {
    const currentStudent = await getEtudiantByUserId(userId);

    const students = await strapi.db.query("api::etudiant.etudiant").findMany({
      where: {
        id: {
          $ne: currentStudent.id,
        },
      },
      populate: ["user", "photo"],
    });

    return students
      .map((student) => ({
        student,
        compatibilityScore: calculateCompatibilityScore(currentStudent, student),
      }))
      .sort((a, b) => b.compatibilityScore - a.compatibilityScore);
  },
};

module.exports.__test = {
  normalizeGenderPreference,
  isGenderCompatible,
  computeMatchScore,
};
