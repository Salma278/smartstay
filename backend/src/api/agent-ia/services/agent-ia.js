"use strict";

const Anthropic = require("@anthropic-ai/sdk");
const notificationService = require("../../notification/services/notification");
const {
  parseUserQuery,
  strictFilterProperties,
  scoreProperty,
  matchRoommate,
  buildNaturalHousingResponse,
} = require("./intent-engine");

let claudeClient = null;
const GEMINI_DEFAULT_MODEL = "gemini-2.5-flash";

const getClaudeClient = () => {
  if (!claudeClient) {
    const apiKey = process.env.ANTHROPIC_API_KEY;
    if (!apiKey) {
      throw new Error("ANTHROPIC_API_KEY n'est pas défini dans les variables d'environnement");
    }
    claudeClient = new Anthropic({ apiKey });
  }
  return claudeClient;
};

const hasClaudeKey = () => Boolean(process.env.ANTHROPIC_API_KEY);
const hasGeminiKey = () => Boolean(process.env.GEMINI_API_KEY);

const callGemini = async (prompt, options = {}) => {
  const { timeout = 30000 } = options;
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    throw new Error("GEMINI_API_KEY n'est pas défini dans les variables d'environnement");
  }

  const model = process.env.GEMINI_MODEL || GEMINI_DEFAULT_MODEL;
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${apiKey}`;

  const controller = new AbortController();
  const timeoutHandle = setTimeout(() => controller.abort(), timeout);

  try {
    const response = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        generationConfig: {
          temperature: 0.35,
          maxOutputTokens: 1024,
        },
        contents: [
          {
            role: "user",
            parts: [{ text: prompt }],
          },
        ],
      }),
      signal: controller.signal,
    });

    const payload = await response.json();

    if (!response.ok) {
      const message = payload?.error?.message || "Erreur Gemini API";
      throw new Error(message);
    }

    const parts = payload?.candidates?.[0]?.content?.parts || [];
    const text = parts
      .map((part) => part?.text || "")
      .join("\n")
      .trim();

    return text || "Gemini n'a pas produit de réponse textuelle.";
  } catch (error) {
    if (error.name === "AbortError") {
      throw new Error("Timeout Gemini API");
    }
    throw error;
  } finally {
    clearTimeout(timeoutHandle);
  }
};

const parsePreferencesField = (preferences) => {
  if (!preferences) {
    return {};
  }

  if (typeof preferences === "string") {
    try {
      const parsed = JSON.parse(preferences);
      return parsed && typeof parsed === "object" ? parsed : {};
    } catch (error) {
      return {};
    }
  }

  return typeof preferences === "object" ? preferences : {};
};

const normalizeText = (value = "") =>
  String(value || "")
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "");

const parseBudgetFromMessage = (message = "") => {
  const lower = normalizeText(message);
  const match =
    lower.match(/(?:moins de|max(?:imum)?|budget(?:\s+max)?)\s*(\d{2,5})/) ||
    lower.match(/(\d{2,5})\s*(?:dt|tnd|dinar|dinars|€|eur)/);
  return match ? Number(match[1]) : null;
};

const parseHousingTypeFromMessage = (message = "") => {
  const lower = normalizeText(message);
  if (lower.includes("studio")) return "studio";
  if (lower.includes("appartement")) return "appartement";
  if (lower.includes("chambre")) return "chambre";
  if (lower.includes("colocation") || lower.includes("coloc")) return "colocation";
  return null;
};

const detectIntent = (message = "") => {
  const lower = normalizeText(message);

  if (/(compare|comparer|comparaison)\b/.test(lower)) return "compare";
  if (/(redige|ecris|ecrire|message).*?(proprietaire|coloc|colocataire)/.test(lower)) {
    return "generate_message";
  }
  if (/(fiable|arnaque|suspect|coherent|coherente|incoherent|incoherente)/.test(lower)) {
    return "analyze_listing";
  }
  if (/(colocation|coloc|colocataire)/.test(lower)) return "matching";
  if (/(logement|studio|appartement|chambre|cherche|je veux|trouve-moi)/.test(lower)) {
    return "recommendations";
  }

  return "general";
};

const buildLocalMessageTemplate = ({ userName, text, logement }) => {
  const greeting = userName ? `Bonjour, je suis ${userName}.` : "Bonjour,";
  const housingPart = logement
    ? `Je suis intéressée par votre logement "${logement.title}" situé à ${logement.location}. `
    : "";

  return `${greeting} ${housingPart}Je vous contacte suite à votre annonce. ${text || "Je souhaiterais savoir s'il est toujours disponible et organiser une visite si possible."} Merci d'avance pour votre retour.`;
};

const scoreForComparison = (logement, budget) => {
  let score = 50;
  if (budget && logement.price) {
    score += logement.price <= budget ? 30 : Math.max(-20, 30 - (logement.price - budget) / 20);
  }
  if (logement.location) score += 10;
  if (logement.rooms) score += 10;
  return Math.max(0, Math.min(100, Math.round(score)));
};

const findMentionedLogements = (message, logements = []) => {
  const lower = normalizeText(message);
  const segments = lower
    .replace(/^(compare|comparer|comparaison)\s*/, "")
    .split(/\set\s/)
    .map((s) => s.trim())
    .filter(Boolean);

  if (segments.length < 2) {
    return logements.slice(0, 2);
  }

  const matched = [];
  for (const segment of segments.slice(0, 2)) {
    const words = segment.split(/\s+/).filter((w) => w.length > 2);
    const found = logements.find((l) => {
      const target = normalizeText(`${l.title || ""} ${l.location || ""}`);
      return words.every((w) => target.includes(w));
    });
    if (found) matched.push(found);
  }

  if (matched.length >= 2) return matched.slice(0, 2);
  return logements.slice(0, 2);
};

const buildPromptContext = ({
  userProfile,
  preferences,
  logements,
  candidates,
  reviews,
  reservationContext,
  request,
}) => {
  const sections = [];

  if (userProfile) {
    sections.push(`Profil utilisateur: ${JSON.stringify(userProfile)}`);
  }

  if (preferences) {
    sections.push(`Préférences: ${JSON.stringify(preferences)}`);
  }

  if (logements && logements.length) {
    sections.push(`Logements trouvés: ${JSON.stringify(logements.slice(0, 10))}`);
  }

  if (candidates && candidates.length) {
    sections.push(`Profils compatibles: ${JSON.stringify(candidates.slice(0, 10))}`);
  }

  if (reviews && reviews.length) {
    sections.push(`Avis: ${JSON.stringify(reviews.slice(0, 10))}`);
  }

  if (reservationContext) {
    sections.push(`Contexte réservation: ${JSON.stringify(reservationContext)}`);
  }

  if (request) {
    sections.push(`Demande utilisateur: ${request}`);
  }

  return sections.join("\n\n");
};

const callClaude = async (prompt, options = {}) => {
  const { maxRetries = 2, timeout = 30000 } = options;
  if (!hasClaudeKey()) {
    throw new Error("ANTHROPIC_API_KEY n'est pas défini dans les variables d'environnement");
  }

  for (let attempt = 0; attempt <= maxRetries; attempt++) {
    try {
      const client = getClaudeClient();

      const response = await Promise.race([
        client.messages.create({
          model: "claude-opus-4-6",
          max_tokens: 1024,
          messages: [
            {
              role: "user",
              content: prompt,
            },
          ],
        }),
        new Promise((_, reject) =>
          setTimeout(() => reject(new Error("Timeout Claude API")), timeout)
        ),
      ]);

      const textContent = response.content.find((block) => block.type === "text");
      if (textContent && textContent.text) {
        return textContent.text;
      }

      return "Claude n'a pas produit de réponse textuelle.";
    } catch (error) {
      strapi.log.error(`Erreur Claude API (tentative ${attempt + 1}/${maxRetries + 1})`, error);

      if (error.status === 429 && attempt < maxRetries) {
        const retryAfter = parseInt(error.headers?.["retry-after"] || 2);
        strapi.log.warn(`Rate limit Claude. Attente ${retryAfter}s avant nouvelle tentative`);
        await new Promise((resolve) => setTimeout(resolve, retryAfter * 1000));
        continue;
      }

      if (error.status === 401) {
        throw new Error("Clé API Claude invalide. Vérifiez ANTHROPIC_API_KEY.");
      }

      if (error.status === 429 && attempt === maxRetries) {
        throw new Error("Limite de requêtes Claude dépassée. Réessayez dans quelques instants.");
      }

      if (attempt === maxRetries) {
        throw error;
      }

      // Attendre avant nouvelle tentative (backoff exponentiel)
      const delay = Math.pow(2, attempt) * 1000;
      await new Promise((resolve) => setTimeout(resolve, delay));
    }
  }
};

const callLlm = async (prompt, options = {}) => {
  if (hasClaudeKey()) {
    return callClaude(prompt, options);
  }

  if (hasGeminiKey()) {
    strapi.log.warn("ANTHROPIC_API_KEY absent, fallback automatique vers Gemini.");
    return callGemini(prompt, options);
  }

  return "Le service IA externe n'est pas configuré. Ajoute ANTHROPIC_API_KEY ou GEMINI_API_KEY dans le fichier .env.";
};

const normalizePreferences = (profile) => {
  const parsedPreferences = parsePreferencesField(profile?.preferences);

  return {
    budget:
      profile?.budgetMax ||
      profile?.budget ||
      parsedPreferences?.budgetMax ||
      parsedPreferences?.budget ||
      null,
    location:
      profile?.preferredLocation ||
      profile?.city ||
      profile?.location ||
      parsedPreferences?.preferredLocation ||
      parsedPreferences?.location ||
      null,
    logementType:
      profile?.preferredHousingType ||
      profile?.typeDeLogement ||
      parsedPreferences?.preferredHousingType ||
      parsedPreferences?.typeDeLogement ||
      null,
    available:
      profile?.availability ||
      parsedPreferences?.available ||
      null,
    rooms:
      profile?.rooms ||
      parsedPreferences?.numberOfRooms ||
      parsedPreferences?.rooms ||
      null,
    preferredGender:
      profile?.preferredGender ||
      parsedPreferences?.preferredGender ||
      null,
    smokingAllowed:
      profile?.smoking ??
      parsedPreferences?.smokingAllowed ??
      parsedPreferences?.smoking ??
      null,
    petsAllowed:
      profile?.pets ??
      parsedPreferences?.petsAllowed ??
      parsedPreferences?.pets ??
      null,
    cleanlinessLevel:
      profile?.cleanliness ||
      parsedPreferences?.cleanlinessLevel ||
      parsedPreferences?.cleanliness ||
      null,
    durationPreference:
      profile?.duration ||
      parsedPreferences?.durationPreference ||
      parsedPreferences?.duration ||
      null,
  };
};

const formatLogement = (logement) => {
  if (!logement) return null;

  return {
    id: logement.id,
    title: logement.title || "Logement",
    location: logement.location || logement.city || logement.address || null,
    price: logement.price ?? null,
    rooms: logement.rooms ?? null,
    type: logement.details || logement.type || null,
    availableFrom: logement.availableFrom || null,
    availableTo: logement.availableTo || null,
    ownerId: logement.owner?.id || logement.owner?.user?.id || null,
  };
};

const formatStudentProfile = (profile) => {
  if (!profile) return null;

  const parsedPreferences = parsePreferencesField(profile.preferences);

  return {
    id: profile.id,
    name:
      profile.user?.username ||
      profile.user?.email ||
      `${profile.prenom || ""} ${profile.nom || ""}`.trim() ||
      null,
    email: profile.user?.email || null,
    gender: profile.gender || parsedPreferences.preferredGender || null,
    preferredGender: parsedPreferences.preferredGender || null,
    smoking: profile.smoking ?? parsedPreferences.smoking ?? null,
    pets: profile.pets ?? parsedPreferences.pets ?? null,
    cleanliness: profile.cleanliness || parsedPreferences.cleanliness || null,
    duration: profile.duration || parsedPreferences.duration || null,
    budget: profile.budget || parsedPreferences.budget || null,
    location: profile.address || parsedPreferences.location || null,
    university: profile.university || null,
    faculty: profile.faculty || null,
  };
};

const getStudentProfile = async (userId) => {
  const profile = await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { user: Number(userId) },
    populate: ["user"],
  });

  if (!profile) {
    throw new Error("Profil étudiant introuvable");
  }

  return profile;
};

const getLogement = async (logementId) => {
  if (!logementId) {
    throw new Error("logementId est requis");
  }

  const logement = await strapi.db.query("api::logement.logement").findOne({
    where: { id: Number(logementId) },
    populate: ["images", "owner"],
  });

  if (!logement) {
    throw new Error("Logement introuvable");
  }

  return logement;
};

const buildRecommendationQuery = (preferences) => {
  const andFilters = [];

  if (preferences.budget) {
    andFilters.push({
      price: { $lte: Number(preferences.budget) },
    });
  }

  if (preferences.location) {
    andFilters.push({
      $or: [
        { location: { $containsi: preferences.location } },
        { city: { $containsi: preferences.location } },
        { address: { $containsi: preferences.location } },
      ],
    });
  }

  if (preferences.logementType) {
    andFilters.push({
      details: { $containsi: preferences.logementType },
    });
  }

  if (preferences.rooms) {
    andFilters.push({
      rooms: { $gte: Number(preferences.rooms) },
    });
  }

  return andFilters.length ? { $and: andFilters } : {};
};

const findLogementRecommendations = async (profile, overrides = {}) => {
  const preferences = normalizePreferences(profile);
  const mergedPreferences = {
    ...preferences,
    ...overrides,
    budget: overrides.budget ?? preferences.budget,
    location: overrides.location ?? preferences.location,
    logementType: overrides.logementType ?? preferences.logementType,
  };
  const where = buildRecommendationQuery(mergedPreferences);

  const logements = await strapi.db.query("api::logement.logement").findMany({
    where,
    populate: ["images", "owner"],
    limit: 10,
    orderBy: { price: "asc" },
  });

  return logements.map(formatLogement).filter(Boolean);
};

const findMatchingProfiles = async (profile, overrides = {}) => {
  const where = { id: { $ne: profile.id } };
  const preferences = normalizePreferences(profile);
  const mergedPreferences = {
    ...preferences,
    ...overrides,
  };

  if (mergedPreferences.preferredGender && mergedPreferences.preferredGender !== "any") {
    where.gender = mergedPreferences.preferredGender;
  }

  if (mergedPreferences.smokingAllowed !== null && mergedPreferences.smokingAllowed !== undefined) {
    where.smoking = mergedPreferences.smokingAllowed;
  }

  if (mergedPreferences.petsAllowed !== null && mergedPreferences.petsAllowed !== undefined) {
    where.pets = mergedPreferences.petsAllowed;
  }

  if (mergedPreferences.cleanlinessLevel) {
    where.cleanliness = mergedPreferences.cleanlinessLevel;
  }

  const candidates = await strapi.db.query("api::etudiant.etudiant").findMany({
    where,
    populate: ["user"],
    limit: 10,
  });

  return candidates.map(formatStudentProfile).filter(Boolean);
};

const fetchReviewItems = async ({ logementId, ownerId }) => {
  const where = {};
  if (logementId) where.logement = Number(logementId);
  if (ownerId) where.logement = { owner: Number(ownerId) };

  return await strapi.db.query("api::review.review").findMany({
    where,
    populate: ["logement", "etudiant", "users_permissions_user"],
    orderBy: { createdAt: "desc" },
    limit: 20,
  });
};

const createAgentNotification = async (userId, title, message) => {
  try {
    if (!userId) return null;

    const notification = await notificationService.createNotification({
      userId: Number(userId),
      title,
      message,
      type: "agent-ia",
      dataRefId: null,
      dataRefType: "agent-ia",
    });

    return notification;
  } catch (err) {
    strapi.log.error("Impossible de créer une notification agent-ia", err);
    return null;
  }
};

const buildClaudePrompt = async ({
  userProfile,
  preferences,
  logements,
  candidates,
  reviews,
  reservationContext,
  request,
  instructions,
}) => {
  const prompt = [
    "Tu es un assistant IA spécialisé dans la recherche de logement étudiant, la colocation et la réservation.",
    "Réponds en français, de manière claire, concise, utile et naturelle.",
    instructions,
    buildPromptContext({
      userProfile,
      preferences,
      logements,
      candidates,
      reviews,
      reservationContext,
      request,
    }),
    "Donne une réponse structurée et exploitable.",
  ]
    .filter(Boolean)
    .join("\n\n");

  return await callLlm(prompt);
};

const rankLogements = (logements = [], parsedQuery = {}) => {
  const strictlyFiltered = strictFilterProperties(logements, parsedQuery);
  return strictlyFiltered
    .map((logement) => {
      const { score, reasons } = scoreProperty(logement, parsedQuery);
      return {
        ...logement,
        relevanceScore: score,
        relevanceReasons: reasons,
      };
    })
    .sort((a, b) => b.relevanceScore - a.relevanceScore);
};

const rankRoommateProfiles = (profiles = [], userPrefs = {}) => {
  return profiles
    .map((candidate) => {
      const result = matchRoommate(userPrefs, candidate);
      return {
        ...candidate,
        compatibilityScore: result.compatibilityScore,
        compatibilityReasons: result.reasons,
      };
    })
    .sort((a, b) => b.compatibilityScore - a.compatibilityScore);
};

const resolveIntent = (parsedQuery = {}) => {
  if (parsedQuery.wantsMessage) return "generate_message";
  if (parsedQuery.wantsComparison) return "compare";
  if (parsedQuery.wantsReliability) return "analyze_listing";
  if (parsedQuery.wantsRoommate) return "matching";
  return "recommendations";
};

module.exports = {
  async chat(user, data = {}) {
    const profile = await getStudentProfile(user.id);
    const request = data.message || data.question || "";
    if (!request) {
      throw new Error("Message utilisateur requis");
    }

    const preferences = normalizePreferences(profile);
    const parsedQuery = parseUserQuery(request, {
      budget: preferences.budget,
      location: preferences.location,
      logementType: preferences.logementType,
    });
    const intent = resolveIntent(parsedQuery);
    const effectiveQuery =
      intent === "recommendations" || intent === "matching"
        ? parsedQuery
        : { ...parsedQuery, type: null };

    const logements = await findLogementRecommendations(profile, {
      budget: effectiveQuery.budget ?? preferences.budget,
      location: effectiveQuery.ville ?? preferences.location,
      logementType: effectiveQuery.type ?? preferences.logementType,
    });
    const rankedLogements = rankLogements(logements, effectiveQuery);

    const candidates = await findMatchingProfiles(profile, {
      preferredGender: parsedQuery.options.includes("entre filles")
        ? "female"
        : preferences.preferredGender || null,
      smokingAllowed: parsedQuery.options.includes("non fumeur")
        ? false
        : preferences.smokingAllowed,
      cleanlinessLevel: parsedQuery.options.includes("calme")
        ? "high"
        : preferences.cleanlinessLevel,
    });
    const userProfile = formatStudentProfile(profile);

    let answer = "";

    if (intent === "generate_message") {
      const preferredLogement = rankedLogements[0] || logements[0] || null;
      answer = await buildClaudePrompt({
        userProfile,
        preferences,
        logements: preferredLogement ? [preferredLogement] : [],
        request,
        instructions:
          "Tu dois rediger un message court, poli et pret a envoyer. Reponds uniquement avec le texte du message, sans explication.",
      });

      if (!answer || answer.length < 20) {
        answer = buildLocalMessageTemplate({
          userName: userProfile?.name,
          text: request,
          logement: preferredLogement,
        });
      }
    } else if (intent === "compare") {
      const comparePoolRaw = await findLogementRecommendations(profile, {
        budget: parsedQuery.budget ?? preferences.budget,
        location: parsedQuery.ville ?? preferences.location,
        logementType: null,
      });
      const comparePool = rankLogements(comparePoolRaw, { ...parsedQuery, type: null });
      const [a, b] = findMentionedLogements(request, comparePool);
      if (a && b) {
        const scoreA = scoreForComparison(a, parsedQuery.budget ?? preferences.budget);
        const scoreB = scoreForComparison(b, parsedQuery.budget ?? preferences.budget);
        const winner = scoreA >= scoreB ? a : b;

        answer = [
          `Comparaison rapide entre "${a.title}" et "${b.title}" :`,
          `- ${a.title}: ${a.price || "N/A"} dt, zone ${a.location || "non precisee"}, score ${scoreA}/100.`,
          `- ${b.title}: ${b.price || "N/A"} dt, zone ${b.location || "non precisee"}, score ${scoreB}/100.`,
          `Je recommande "${winner.title}" pour ton profil actuel.`,
        ].join("\n");
      } else {
        answer = "Je n'ai pas pu identifier clairement les deux logements a comparer. Donne leurs noms exacts.";
      }
    } else if (intent === "analyze_listing") {
      const target = rankedLogements[0] || logements[0];
      if (!target) {
        answer = "Je n'ai pas assez d'informations sur l'annonce. Donne le nom exact du logement pour une analyse fiable.";
      } else {
        const riskSignals = [];
        if (!target.location) riskSignals.push("localisation incomplète");
        if (target.price && target.price < 120) riskSignals.push("prix anormalement bas");
        if (!target.title || target.title.length < 4) riskSignals.push("titre peu informatif");
        const verdict = riskSignals.length >= 2 ? "plutôt suspecte" : "globalement acceptable";
        answer = `Cette annonce semble ${verdict}. ${riskSignals.length ? `Points d'attention: ${riskSignals.join(", ")}.` : "Je te conseille quand même de verifier identité du propriétaire, contrat et visite sur place."}`;
      }
    } else if (intent === "matching") {
      const userPrefs = {
        budget: parsedQuery.budget ?? preferences.budget,
        ville: parsedQuery.ville ?? preferences.location,
        preferredGender: parsedQuery.options.includes("entre filles")
          ? "female"
          : preferences.preferredGender || "any",
        nonSmoker: parsedQuery.options.includes("non fumeur"),
        cleanliness: parsedQuery.options.includes("calme") ? "high" : preferences.cleanlinessLevel,
      };
      const rankedCandidates = rankRoommateProfiles(candidates, userPrefs).slice(0, 5);
      const summary = await buildClaudePrompt({
        userProfile,
        preferences,
        candidates: rankedCandidates,
        request,
        instructions:
          "Reponds en 6 lignes max. Propose des profils compatibles avec score et raison en restant tres concret.",
      });
      answer = summary;
    } else if (intent === "recommendations") {
      const topResults = rankedLogements.slice(0, 5);
      const naturalIntro = buildNaturalHousingResponse(parsedQuery, topResults);
      const summary = await buildClaudePrompt({
        userProfile,
        preferences: {
          ...preferences,
          budget: parsedQuery.budget ?? preferences.budget,
          logementType: parsedQuery.type ?? preferences.logementType,
          location: parsedQuery.ville ?? preferences.location,
        },
        logements: topResults,
        request,
        instructions:
          "Reponds en 6 lignes max. Reformule la demande puis recommande 2-3 logements maximum avec justification courte.",
      });
      answer = `${naturalIntro}\n\n${summary}`;
    } else {
      answer = await buildClaudePrompt({
        userProfile,
        preferences,
        logements: rankedLogements,
        candidates,
        request,
        instructions:
          "Reponds en francais simple, clair et utile, sans inventer d'informations.",
      });
    }

    return {
      message: "Réponse générée par l'agent IA",
      data: {
        answer,
        intent,
        context: {
          preferences,
          parsedQuery,
          logements: rankedLogements,
          candidates,
        },
      },
    };
  },

  async recommendations(user) {
    const profile = await getStudentProfile(user.id);
    const preferences = normalizePreferences(profile);
    const logements = await findLogementRecommendations(profile, preferences);
    const parsedQuery = parseUserQuery("", {
      budget: preferences.budget,
      location: preferences.location,
      logementType: preferences.logementType,
    });
    const rankedLogements = rankLogements(logements, parsedQuery);
    const top = rankedLogements.slice(0, 5);
    const naturalIntro = buildNaturalHousingResponse(parsedQuery, top);

    const summary = await buildClaudePrompt({
      userProfile: formatStudentProfile(profile),
      preferences,
      logements: top,
      request:
        "Fournis une recommandation de logements selon ce profil et explique pourquoi ces logements sont pertinents.",
      instructions:
        "Explique pourquoi chaque logement est adapté aux préférences de l'utilisateur.",
    });

    return {
      message: "Recommandations générées avec succès",
      data: {
        logements: top,
        summary: `${naturalIntro}\n\n${summary}`,
      },
    };
  },

  async matching(user) {
    const profile = await getStudentProfile(user.id);
    const preferences = normalizePreferences(profile);
    const candidates = await findMatchingProfiles(profile, preferences);
    const rankedCandidates = rankRoommateProfiles(candidates, {
      budget: preferences.budget,
      ville: preferences.location,
      preferredGender: preferences.preferredGender || "any",
      nonSmoker: preferences.smokingAllowed === false,
      cleanliness: preferences.cleanlinessLevel,
    }).slice(0, 10);

    const summary = await buildClaudePrompt({
      userProfile: formatStudentProfile(profile),
      preferences,
      candidates: rankedCandidates,
      request:
        "Présente les profils compatibles et explique pourquoi ils conviennent pour une colocation.",
      instructions:
        "Mets en avant la compatibilité sur le budget, la localisation, les préférences et le style de vie.",
    });

    return {
      message: "Matching généré avec succès",
      data: {
        candidates: rankedCandidates,
        summary,
      },
    };
  },

  async generateMessage(user, data = {}) {
    const profile = await getStudentProfile(user.id);
    const preferences = normalizePreferences(profile);

    const action = data.action || data.type;
    if (!action) {
      throw new Error("Type d'action requis pour la génération de message");
    }

    const targetLogement = data.logementId
      ? formatLogement(await getLogement(data.logementId))
      : null;

    const answer = await buildClaudePrompt({
      userProfile: formatStudentProfile(profile),
      preferences,
      logements: targetLogement ? [targetLogement] : [],
      request: `Génère un message automatique pour ${action}.`,
      instructions: `Rédige un message poli, naturel et actionnable pour ${action}.`,
    });

    if (data.notifyOwner && targetLogement?.ownerId) {
      await createAgentNotification(
        targetLogement.ownerId,
        "Message IA pour propriétaire",
        answer
      );
    }

    return {
      message: "Message IA généré",
      data: {
        generatedMessage: answer,
        target: targetLogement,
      },
    };
  },

  async analyzeReviews(user, data = {}) {
    const { logementId, ownerId } = data;

    if (!logementId && !ownerId) {
      throw new Error("logementId ou ownerId requis pour analyser des avis");
    }

    const reviews = await fetchReviewItems({ logementId, ownerId });

    const reviewSummary = reviews.map((review) => ({
      id: review.id,
      rating: review.rating,
      comment: review.comment || review.message || "",
      createdAt: review.createdAt,
      logementId: review.logement?.id || null,
      studentId: review.etudiant?.id || null,
    }));

    const answer = await buildClaudePrompt({
      reviews: reviewSummary,
      request:
        "Analyse ces avis et donne un résumé clair, les points forts et les points d'amélioration.",
      instructions:
        "Fournis un résumé utile pour un étudiant qui doit décider rapidement.",
    });

    return {
      message: "Analyse d'avis générée",
      data: {
        reviews: reviewSummary,
        summary: answer,
      },
    };
  },

  async suggestReservation(user, data = {}) {
    const profile = await getStudentProfile(user.id);
    const preferences = normalizePreferences(profile);
    const logement = await getLogement(data.logementId);

    const reservationContext = {
      preferredStartDate: data.startDate || data.preferredStartDate || null,
      preferredEndDate: data.endDate || data.preferredEndDate || null,
      durationPreference: preferences.durationPreference,
      requestedBudget: preferences.budget,
    };

    const answer = await buildClaudePrompt({
      userProfile: formatStudentProfile(profile),
      preferences,
      logements: [formatLogement(logement)],
      reservationContext,
      request:
        "Suggère des dates de réservation ou des ajustements pour réserver ce logement avec succès.",
      instructions:
        "Vérifie si les dates proposées sont réalistes et propose des alternatives si nécessaire.",
    });

    return {
      message: "Suggestion de réservation générée",
      data: {
        logement: formatLogement(logement),
        reservationContext,
        suggestion: answer,
      },
    };
  },

  async explainMatch(user, data = {}) {
    const profile = await getStudentProfile(user.id);
    const preferences = normalizePreferences(profile);

    if (!data.logementId && !data.profileId) {
      throw new Error("logementId ou profileId requis pour expliquer un match");
    }

    let explanationTarget;
    let targetLabel;

    if (data.logementId) {
      const logement = await getLogement(data.logementId);
      explanationTarget = formatLogement(logement);
      targetLabel = `logement ${logement.id}`;
    } else {
      const candidate = await strapi.db.query("api::etudiant.etudiant").findOne({
        where: { id: Number(data.profileId) },
        populate: ["user"],
      });

      if (!candidate) {
        throw new Error("Profil de colocation introuvable");
      }

      explanationTarget = formatStudentProfile(candidate);
      targetLabel = `profil ${candidate.id}`;
    }

    const answer = await buildClaudePrompt({
      userProfile: formatStudentProfile(profile),
      preferences,
      logements: data.logementId ? [explanationTarget] : [],
      candidates: data.profileId ? [explanationTarget] : [],
      request: `Explique pourquoi ce ${targetLabel} est un bon match pour cet étudiant.`,
      instructions:
        "Base-toi sur le budget, la localisation, le type de logement, les préférences et la compatibilité générale.",
    });

    return {
      message: "Explication de matching générée",
      data: {
        target: explanationTarget,
        explanation: answer,
      },
    };
  },

  /**
   * New Method: Intelligent Search
   * Orchestrates the full pipeline: Parse → Filter → Score → Explain
   * @param {string} userId - User ID
   * @param {string} userMessage - Natural language search query
   * @param {string} searchType - "logement" or "colocation"
   * @returns {object} Ranked and explained results
   */
  async search(userId, userMessage, searchType = "logement") {
    try {
      // Import new services
      const queryParser = require("./query-parser");
      const dbQueryBuilder = require("./db-query-builder");
      const scoringEngine = require("./scoring-engine");
      const explanationGenerator = require("./explanation-generator");

      // 1. Get user profile
      const user = await strapi.db.query("plugin::users-permissions.user").findOne({
        where: { id: userId },
      });

      if (!user) {
        throw new Error("Utilisateur non trouvé");
      }

      const userProfile = await getStudentProfile(userId);
      if (!userProfile) {
        throw new Error("Profil étudiant non configuré");
      }

      // 2. Parse user query into structured criteria
      strapi.log.info(`[SEARCH] Parsing: "${userMessage}"`);
      const criteria = await queryParser.parseUserQuery(userMessage, {
        budget: userProfile.budget,
        preferredLocation: userProfile.preferredLocation,
        preferences: parsePreferencesField(userProfile.preferences),
      });

      // Check if clarification is needed
      if (queryParser.needsClarification(criteria)) {
        strapi.log.warn(`[SEARCH] Query needs clarification`);
        const clarifications = queryParser.generateClarificationPrompt(criteria);
        return {
          status: 400,
          message: "Votre recherche est ambiguë. Veuillez préciser:",
          data: {
            clarifications_needed: clarifications,
            criteria_extracted: criteria,
          },
        };
      }

      // 3. Build and execute database query
      strapi.log.info(`[SEARCH] Building DB query...`);
      const dbQuery =
        searchType === "colocation"
          ? await dbQueryBuilder.buildColocationQuery(criteria, userId)
          : await dbQueryBuilder.buildLogementQuery(criteria, userProfile);

      const candidates = await strapi.db
        .query(searchType === "colocation" ? "api::etudiant.etudiant" : "api::logement.logement")
        .findMany(dbQuery);

      strapi.log.info(`[SEARCH] Found ${candidates.length} candidates from DB`);

      // Handle no results
      if (candidates.length === 0) {
        const noResultsMessage = await explanationGenerator.generateNoResultsExplanation(criteria);
        return {
          status: 200,
          message: noResultsMessage,
          data: {
            results: [],
            totalCount: 0,
            searchCriteria: criteria,
            recommendations: [
              "Augmentez votre budget",
              "Élargissez votre localisation",
              "Assouplissez vos préférences",
            ],
          },
        };
      }

      // 4. Post-filter by distance if needed
      let filtered = candidates;
      if (criteria.distance && userProfile.latitude && userProfile.longitude) {
        filtered = dbQueryBuilder.filterByDistance(
          candidates,
          userProfile.latitude,
          userProfile.longitude,
          criteria.distance
        );
        strapi.log.info(`[SEARCH] After distance filter: ${filtered.length} candidates`);
      }

      // 5. Score and rank candidates
      strapi.log.info(`[SEARCH] Scoring candidates...`);
      const scored =
        searchType === "colocation"
          ? await scoringEngine.scoreRoommates(filtered, userProfile, criteria)
          : await scoringEngine.scoreLogements(filtered, userProfile, criteria);

      // 6. Generate explanations for top results
      strapi.log.info(`[SEARCH] Generating explanations...`);
      const explained =
        searchType === "colocation"
          ? await explanationGenerator.generateRoommateExplanations(scored, userProfile)
          : await explanationGenerator.generateLogementExplanations(scored, userProfile, criteria);

      // 7. Store search preferences for future queries
      try {
        await strapi.db.query("api::etudiant.etudiant").update({
          where: { id: userProfile.id },
          data: {
            lastSearchCriteria: JSON.stringify(criteria),
            lastSearchDate: new Date(),
          },
        });
      } catch (err) {
        strapi.log.warn("Could not store search preferences:", err.message);
        // Don't fail if we can't store preferences
      }

      // 8. Return ranked results with explanations
      strapi.log.info(`[SEARCH] Returning top 10 results`);
      return {
        status: 200,
        message: `Trouvé ${explained.length} ${searchType === "colocation" ? "colocataires" : "logements"} compatibles. Classés par compatibilité.`,
        data: {
          results: explained.slice(0, 10), // Top 10 results
          totalCount: explained.length,
          searchCriteria: criteria,
          confidence: criteria.confidence,
          ambiguous_fields: criteria.ambiguous_fields || [],
        },
      };
    } catch (error) {
      strapi.log.error("[SEARCH] Error:", error);

      if (error.message.includes("ANTHROPIC_API_KEY")) {
        return {
          status: 500,
          message: "Configuration error: Claude API not available",
          data: { error: "ANTHROPIC_API_KEY not configured" },
        };
      }

      if (error.message.includes("rate")) {
        return {
          status: 429,
          message: "Service temporary overloaded. Please retry in a few seconds.",
          data: { error: "Rate limited" },
        };
      }

      return {
        status: 500,
        message: "Erreur lors de la recherche",
        data: { error: error.message },
      };
    }
  },

  /**
   * Refine search: Find "better" results by relaxing criteria
   */
  async refineSearch(userId, currentCriteria, relaxation = {}) {
    try {
      // Relax constraints slightly
      const relaxedCriteria = {
        ...currentCriteria,
        budget: {
          ...currentCriteria.budget,
          max: (currentCriteria.budget?.max || 0) + (relaxation.budgetIncrease || 50),
        },
        distance: (currentCriteria.distance || 5) + (relaxation.distanceIncrease || 2),
        preferences: {
          ...currentCriteria.preferences,
          ...relaxation.relaxedPreferences,
        },
      };

      // Re-execute search with relaxed criteria
      const userProfile = await getStudentProfile(userId);
      strapi.log.info("[REFINE] Relaxing search criteria");

      const dbQueryBuilder = require("./db-query-builder");
      const scoringEngine = require("./scoring-engine");
      const explanationGenerator = require("./explanation-generator");

      const dbQuery = await dbQueryBuilder.buildLogementQuery(relaxedCriteria, userProfile);
      const candidates = await strapi.db
        .query("api::logement.logement")
        .findMany(dbQuery);

      if (candidates.length === 0) {
        return {
          status: 200,
          message: "Aucun logement supplémentaire trouvé même avec les critères assouplis.",
          data: { results: [] },
        };
      }

      const scored = await scoringEngine.scoreLogements(candidates, userProfile, relaxedCriteria);
      const explained = await explanationGenerator.generateLogementExplanations(
        scored,
        userProfile,
        relaxedCriteria
      );

      return {
        status: 200,
        message: `Trouvé ${explained.length} logements supplémentaires avec critères assouplis.`,
        data: {
          results: explained.slice(0, 10),
          totalCount: explained.length,
          relaxedCriteria,
          note: "Ces résultats incluent des logements légèrement hors de vos critères initiaux.",
        },
      };
    } catch (error) {
      strapi.log.error("[REFINE] Error:", error);
      return {
        status: 500,
        message: "Erreur lors du raffinage",
        data: { error: error.message },
      };
    }
  },
};

