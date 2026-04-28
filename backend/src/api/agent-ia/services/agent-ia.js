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

const APPROVED_STATUSES = ["approved", "APPROVED"];
const ACTIVE_BOOKING_STATUSES = ["pending", "accepted", "confirmed"];
const BOOKING_CONFIRMATION_TTL_MS = 15 * 60 * 1000;
const bookingConfirmations = new Map();
const cancelConfirmations = new Map();

const SMART_CITY_DICTIONARY = [
  "tunis",
  "jendouba",
  "kef",
  "le kef",
  "sfax",
  "sousse",
  "monastir",
  "nabeul",
  "ariana",
  "manouba",
  "bizerte",
  "gabes",
  "kairouan",
  "beja",
  "béja",
  "mahdia",
];

const smartTypeFromText = (message = "") => {
  const lower = normalizeText(message);
  if (lower.includes("studio")) return "studio";
  if (lower.includes("appartement") || lower.includes("apprt")) return "appartement";
  if (lower.includes("colocation") || lower.includes("coloc")) return "colocation";
  if (lower.includes("chambre")) return "chambre";
  return null;
};

const smartCityFromText = (message = "") => {
  const lower = normalizeText(message);
  const city = SMART_CITY_DICTIONARY.find((item) => lower.includes(item));
  if (!city) return null;
  return city === "le kef" ? "kef" : city;
};

const parseDateFromText = (message = "") => {
  const lower = normalizeText(message);
  const iso = lower.match(/\b(20\d{2}-\d{2}-\d{2})\b/);
  if (iso) return iso[1];

  const slash = lower.match(/\b(\d{2})\/(\d{2})\/(20\d{2})\b/);
  if (!slash) return null;

  const dd = slash[1];
  const mm = slash[2];
  const yyyy = slash[3];
  return `${yyyy}-${mm}-${dd}`;
};

const parseIdsFromText = (message = "") => {
  const lower = normalizeText(message);
  const explicit = [...lower.matchAll(/(?:id|logement|reservation|re[́e]servation|booking|#)\s*(\d{1,8})/g)]
    .map((m) => Number(m[1]))
    .filter(Number.isFinite);

  const plain = [...lower.matchAll(/\b(\d{1,8})\b/g)]
    .map((m) => Number(m[1]))
    .filter(Number.isFinite);

  return {
    explicit: [...new Set(explicit)],
    plain: [...new Set(plain)],
    merged: [...new Set([...explicit, ...plain])],
  };
};

const parseEntitiesFromChat = (message = "", data = {}) => {
  const ids = parseIdsFromText(message);
  const payloadEntities = data.entities && typeof data.entities === "object" ? data.entities : {};

  return {
    city: payloadEntities.city || data.city || smartCityFromText(message),
    maxPrice:
      payloadEntities.maxPrice ||
      data.maxPrice ||
      parseBudgetFromMessage(message) ||
      null,
    type: payloadEntities.type || data.type || smartTypeFromText(message),
    logementId:
      Number(payloadEntities.logementId || data.logementId || ids.explicit[0]) || null,
    logementIds:
      Array.isArray(payloadEntities.logementIds)
        ? payloadEntities.logementIds.map((v) => Number(v)).filter(Number.isFinite)
        : ids.explicit.slice(0, 4),
    reservationId:
      Number(payloadEntities.reservationId || data.reservationId || ids.explicit[0]) || null,
    date: payloadEntities.date || data.date || parseDateFromText(message),
    startDate: payloadEntities.startDate || data.startDate || null,
    endDate: payloadEntities.endDate || data.endDate || null,
    confirmBooking:
      data.confirmBooking === true ||
      /\b(oui|ok|confirme|confirm[eé]|valide|vas-y|go)\b/.test(normalizeText(message)),
    confirmAction:
      data.confirmAction === true ||
      data.confirmBooking === true ||
      /\b(oui|ok|confirme|confirm[eé]|valide|vas-y|go)\b/.test(normalizeText(message)),
  };
};

const detectIntentSmartStay = (message = "", entities = {}, userId = null) => {
  const lower = normalizeText(message);
  const pendingBooking = userId ? bookingConfirmations.get(Number(userId)) : null;
  const pendingCancel = userId ? cancelConfirmations.get(Number(userId)) : null;

  if ((entities.confirmBooking || entities.confirmAction) && pendingBooking?.logementId) {
    return "create_booking";
  }
  if (entities.confirmAction && pendingCancel?.reservationId) {
    return "cancel_booking";
  }
  if (/(annule|annuler|supprime).*(reservation|booking|demande)|^annule/.test(lower)) {
    return "cancel_booking";
  }
  if (/(mes reservations|mes reservations|mes bookings|mes demandes|montre mes reservations)/.test(lower)) {
    return "read_my_bookings";
  }
  if (/(reserve|reserver|booking)/.test(lower)) return "create_booking";
  if (/(faire|creer|cr[ée]er|demande).*(reservation)/.test(lower)) return "create_booking";
  if (/(compare|comparaison|comparer)/.test(lower)) return "compare_logements";
  if (/(recommande|suggestion|suggest|meilleur|best)/.test(lower)) return "recommend_logements";
  if (/(detail|details|infos|info).*(logement)|ce logement/.test(lower)) {
    return "get_logement_details";
  }
  if (/(disponible|disponibilite|availability)/.test(lower)) {
    return entities.logementId ? "check_logement_availability" : "search_logements";
  }
  if (
    /(cherche|trouve|logement|studio|appartement|colocation|moins de|tnd|dt|a |à )/.test(lower) ||
    entities.city ||
    entities.maxPrice ||
    entities.type
  ) {
    return "search_logements";
  }
  return "general";
};

const getEtudiantProfileByUserId = async (userId) => {
  const student = await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { user: Number(userId) },
    populate: ["user"],
  });
  if (!student) {
    throw new Error("Profil étudiant introuvable");
  }
  return student;
};

const buildApprovedLogementWhere = (entities = {}) => {
  const andFilters = [
    { moderationStatus: { $in: APPROVED_STATUSES } },
  ];

  if (entities.city) {
    andFilters.push({
      $or: [
        { city: { $containsi: entities.city } },
        { location: { $containsi: entities.city } },
        { address: { $containsi: entities.city } },
      ],
    });
  }

  if (entities.maxPrice) {
    andFilters.push({ price: { $lte: Number(entities.maxPrice) } });
  }

  if (entities.type && entities.type !== "chambre") {
    andFilters.push({ details: { $containsi: entities.type } });
  }

  return { $and: andFilters };
};

const toPublicLogement = (logement = {}, withDetails = false) => {
  const imageUrls = Array.isArray(logement.images)
    ? logement.images
        .map((img) => img?.url)
        .filter((url) => typeof url === "string" && url.trim().length > 0)
    : [];

  const owner = logement.owner || {};
  const ownerUser = owner.user || {};
  const ownerInfo = {
    id: owner.id || null,
    name: owner.agencyName || ownerUser.username || "Propriétaire",
    verified: Boolean(owner.verified),
  };

  const dto = {
    id: logement.id,
    title: logement.title || "Logement",
    city: logement.city || logement.location || null,
    price: logement.price !== undefined && logement.price !== null ? Number(logement.price) : null,
    type: logement.details || null,
    availableNow: logement.availableNow === true,
    rooms: logement.rooms ?? null,
    amenities: Array.isArray(logement.amenities) ? logement.amenities : [],
  };

  if (withDetails) {
    dto.description = logement.description || null;
    dto.images = imageUrls;
    dto.owner = ownerInfo;
  }

  return dto;
};

const hasAcceptedBookingConflict = async (logementId, startDate = null, endDate = null) => {
  const where = {
    logement: Number(logementId),
    type: "booking",
    status: "accepted",
  };

  if (startDate && endDate) {
    where.$and = [
      { startDate: { $lte: endDate } },
      { endDate: { $gte: startDate } },
    ];
  } else {
    const today = new Date().toISOString().slice(0, 10);
    where.$or = [
      { startDate: null },
      { endDate: null },
      { endDate: { $gte: today } },
    ];
  }

  const count = await strapi.db.query("api::reservation.reservation").count({ where });
  return count > 0;
};

const hasActiveBookingConflict = async (logementId, startDate = null, endDate = null) => {
  const where = {
    logement: Number(logementId),
    type: "booking",
    status: { $in: ACTIVE_BOOKING_STATUSES },
  };

  if (startDate && endDate) {
    where.$and = [
      { startDate: { $lte: endDate } },
      { endDate: { $gte: startDate } },
    ];
  } else {
    const today = new Date().toISOString().slice(0, 10);
    where.$or = [
      { startDate: null },
      { endDate: null },
      { endDate: { $gte: today } },
    ];
  }

  const count = await strapi.db.query("api::reservation.reservation").count({ where });
  return count > 0;
};

const checkLogementAvailability = async (logement, entities = {}) => {
  if (!logement || logement.availableNow === false) {
    return { available: false, reason: "Logement indisponible actuellement." };
  }

  const hasConflict = await hasAcceptedBookingConflict(
    logement.id,
    entities.startDate || entities.date || null,
    entities.endDate || entities.date || null
  );

  if (hasConflict) {
    return { available: false, reason: "Logement déjà réservé sur la période demandée." };
  }

  return { available: true, reason: "Logement disponible." };
};

const compareLogementPair = (a, b) => {
  const scoreA = scoreForComparison(a, null);
  const scoreB = scoreForComparison(b, null);
  return {
    first: a,
    second: b,
    winner: scoreA >= scoreB ? a : b,
    scoreA,
    scoreB,
  };
};

const executeAction = async ({ user, intent, entities, message }) => {
  const safeEntities = { ...entities };
  const userId = Number(user.id);
  const student = await getEtudiantProfileByUserId(userId);
  const pendingBooking = bookingConfirmations.get(userId);
  const pendingCancel = cancelConfirmations.get(userId);

  if (intent === "create_booking" && !safeEntities.logementId && pendingBooking?.logementId) {
    safeEntities.logementId = pendingBooking.logementId;
  }
  if (
    intent === "cancel_booking" &&
    !safeEntities.reservationId &&
    safeEntities.confirmAction &&
    pendingCancel?.reservationId
  ) {
    safeEntities.reservationId = pendingCancel.reservationId;
  }

  switch (intent) {
    case "search_logements": {
      const logements = await strapi.db.query("api::logement.logement").findMany({
        where: buildApprovedLogementWhere(safeEntities),
        populate: ["images", "owner", "owner.user"],
        orderBy: [{ price: "asc" }, { createdAt: "desc" }],
        limit: 12,
      });

      return {
        intent,
        entities: safeEntities,
        data: {
          logements: logements.map((item) => toPublicLogement(item)),
          count: logements.length,
        },
      };
    }
    case "get_logement_details": {
      if (!safeEntities.logementId) {
        return {
          intent,
          entities: safeEntities,
          error: "LOGEMENT_ID_REQUIRED",
        };
      }

      const logement = await strapi.db.query("api::logement.logement").findOne({
        where: {
          id: Number(safeEntities.logementId),
          moderationStatus: { $in: APPROVED_STATUSES },
        },
        populate: ["images", "owner", "owner.user"],
      });

      if (!logement) {
        return { intent, entities: safeEntities, error: "LOGEMENT_NOT_FOUND" };
      }

      return {
        intent,
        entities: safeEntities,
        data: { logement: toPublicLogement(logement, true) },
      };
    }
    case "check_logement_availability": {
      if (!safeEntities.logementId) {
        return {
          intent,
          entities: safeEntities,
          error: "LOGEMENT_ID_REQUIRED",
        };
      }

      const logement = await strapi.db.query("api::logement.logement").findOne({
        where: {
          id: Number(safeEntities.logementId),
          moderationStatus: { $in: APPROVED_STATUSES },
        },
      });

      if (!logement) {
        return { intent, entities: safeEntities, error: "LOGEMENT_NOT_FOUND" };
      }

      const availability = await checkLogementAvailability(logement, safeEntities);
      return {
        intent,
        entities: safeEntities,
        data: {
          logement: toPublicLogement(logement),
          availability,
        },
      };
    }
    case "create_booking": {
      if (!safeEntities.logementId) {
        return {
          intent,
          entities: safeEntities,
          error: "LOGEMENT_ID_REQUIRED",
        };
      }

      const logement = await strapi.db.query("api::logement.logement").findOne({
        where: {
          id: Number(safeEntities.logementId),
          moderationStatus: { $in: APPROVED_STATUSES },
        },
        populate: ["owner", "owner.user"],
      });

      if (!logement) {
        return { intent, entities: safeEntities, error: "LOGEMENT_NOT_FOUND" };
      }

      const availability = await checkLogementAvailability(logement, safeEntities);
      if (!availability.available) {
        return { intent, entities: safeEntities, error: "LOGEMENT_UNAVAILABLE", data: { availability } };
      }

      const hasActiveConflict = await hasActiveBookingConflict(
        logement.id,
        safeEntities.startDate || safeEntities.date || null,
        safeEntities.endDate || safeEntities.date || null
      );
      if (hasActiveConflict) {
        return { intent, entities: safeEntities, error: "LOGEMENT_ALREADY_RESERVED" };
      }

      if (!safeEntities.confirmBooking) {
        bookingConfirmations.set(userId, {
          logementId: Number(safeEntities.logementId),
          createdAt: Date.now(),
        });
        return {
          intent,
          entities: safeEntities,
          requiresConfirmation: true,
          data: { logement: toPublicLogement(logement, true) },
        };
      }

      const reservation = await strapi.entityService.create("api::reservation.reservation", {
        data: {
          type: "booking",
          status: "pending",
          requestedDate: new Date().toISOString(),
          student: Number(student.id),
          logement: Number(logement.id),
          startDate: safeEntities.startDate || safeEntities.date || null,
          endDate: safeEntities.endDate || safeEntities.date || null,
          message: `Réservation créée via agent IA (${message || "chat"})`,
        },
        populate: {
          logement: true,
          student: true,
        },
      });

      bookingConfirmations.delete(userId);

      return {
        intent,
        entities: safeEntities,
        data: {
          reservation: {
            id: reservation.id,
            status: reservation.status,
            type: reservation.type,
            logementId: logement.id,
          },
          logement: toPublicLogement(logement),
        },
      };
    }
    case "cancel_booking": {
      let reservationId = safeEntities.reservationId;
      if (!reservationId) {
        const activeReservations = await strapi.db.query("api::reservation.reservation").findMany({
          where: {
            student: Number(student.id),
            type: "booking",
            status: { $in: ACTIVE_BOOKING_STATUSES },
          },
          populate: ["logement"],
          orderBy: { createdAt: "desc" },
          limit: 20,
        });

        if (activeReservations.length === 1) {
          reservationId = activeReservations[0].id;
          cancelConfirmations.set(userId, {
            reservationId: Number(reservationId),
            createdAt: Date.now(),
          });
          return {
            intent,
            entities: {
              ...safeEntities,
              reservationId: Number(reservationId),
            },
            action: "cancel_booking",
            requiresConfirmation: true,
            data: {
              reservation: {
                id: activeReservations[0].id,
                status: activeReservations[0].status,
                logement: activeReservations[0].logement
                  ? toPublicLogement(activeReservations[0].logement)
                  : null,
              },
            },
          };
        } else if (activeReservations.length > 1) {
          return {
            intent,
            entities: safeEntities,
            action: "cancel_booking",
            options: activeReservations.map((item) => ({
              id: item.id,
              title: item.logement?.title || `Réservation ${item.id}`,
              city: item.logement?.city || item.logement?.location || null,
            })),
            data: {
              options: activeReservations.map((item) => ({
                id: item.id,
                title: item.logement?.title || `Réservation ${item.id}`,
                city: item.logement?.city || item.logement?.location || null,
              })),
            },
          };
        } else {
          return {
            intent,
            entities: safeEntities,
            error: "NO_ACTIVE_BOOKINGS",
            data: { activeCount: 0 },
          };
        }
      }

      const reservation = await strapi.db.query("api::reservation.reservation").findOne({
        where: {
          id: Number(reservationId),
          student: Number(student.id),
        },
        populate: ["logement"],
      });

      if (!reservation) {
        return { intent, entities: safeEntities, error: "RESERVATION_NOT_FOUND_OR_FORBIDDEN" };
      }

      if (reservation.status === "cancelled") {
        return {
          intent,
          entities: safeEntities,
          error: "RESERVATION_ALREADY_CANCELLED",
          data: { reservationId: reservation.id },
        };
      }

      if (
        safeEntities.confirmAction &&
        (!pendingCancel || Number(pendingCancel.reservationId) !== Number(reservation.id))
      ) {
        cancelConfirmations.set(userId, {
          reservationId: Number(reservation.id),
          createdAt: Date.now(),
        });
        return {
          intent,
          entities: {
            ...safeEntities,
            reservationId: Number(reservation.id),
          },
          action: "cancel_booking",
          requiresConfirmation: true,
          data: {
            reservation: {
              id: reservation.id,
              status: reservation.status,
              logement: reservation.logement
                ? toPublicLogement(reservation.logement)
                : null,
            },
          },
        };
      }

      if (!safeEntities.confirmAction) {
        cancelConfirmations.set(userId, {
          reservationId: Number(reservation.id),
          createdAt: Date.now(),
        });
        return {
          intent,
          entities: {
            ...safeEntities,
            reservationId: Number(reservation.id),
          },
          action: "cancel_booking",
          requiresConfirmation: true,
          data: {
            reservation: {
              id: reservation.id,
              status: reservation.status,
              logement: reservation.logement
                ? toPublicLogement(reservation.logement)
                : null,
            },
          },
        };
      }

      const updated = await strapi.entityService.update("api::reservation.reservation", Number(reservation.id), {
        data: { status: "cancelled" },
        populate: ["logement"],
      });

      cancelConfirmations.delete(userId);

      return {
        intent,
        entities: safeEntities,
        data: {
          reservation: {
            id: updated.id,
            status: updated.status,
            logementId: updated.logement?.id || null,
          },
        },
      };
    }
    case "read_my_bookings": {
      const bookings = await strapi.db.query("api::reservation.reservation").findMany({
        where: {
          student: Number(student.id),
          type: "booking",
        },
        populate: ["logement", "logement.images", "logement.owner", "logement.owner.user"],
        orderBy: { createdAt: "desc" },
        limit: 20,
      });

      return {
        intent,
        entities: safeEntities,
        data: {
          reservations: bookings.map((booking) => ({
            id: booking.id,
            status: booking.status,
            requestedDate: booking.requestedDate || null,
            startDate: booking.startDate || null,
            endDate: booking.endDate || null,
            logement: booking.logement ? toPublicLogement(booking.logement) : null,
          })),
        },
      };
    }
    case "recommend_logements": {
      const logements = await strapi.db.query("api::logement.logement").findMany({
        where: buildApprovedLogementWhere(safeEntities),
        populate: ["images", "owner", "owner.user"],
        orderBy: [{ availableNow: "desc" }, { price: "asc" }],
        limit: 6,
      });

      const recommended = logements
        .map((item) => toPublicLogement(item))
        .map((item) => ({
          ...item,
          matchScore: Math.max(
            0,
            100 -
              (safeEntities.maxPrice && item.price ? Math.max(0, item.price - safeEntities.maxPrice) : 0) -
              (safeEntities.city && item.city && !normalizeText(item.city).includes(normalizeText(safeEntities.city)) ? 20 : 0)
          ),
        }))
        .sort((a, b) => b.matchScore - a.matchScore);

      return {
        intent,
        entities: safeEntities,
        data: {
          logements: recommended,
          count: recommended.length,
        },
      };
    }
    case "compare_logements": {
      const comparedIds = (safeEntities.logementIds || [])
        .map((id) => Number(id))
        .filter(Number.isFinite)
        .slice(0, 2);

      if (comparedIds.length < 2) {
        return {
          intent,
          entities: safeEntities,
          error: "TWO_LOGEMENTS_REQUIRED",
        };
      }

      const logements = await strapi.db.query("api::logement.logement").findMany({
        where: {
          id: { $in: comparedIds },
          moderationStatus: { $in: APPROVED_STATUSES },
        },
        populate: ["images", "owner", "owner.user"],
      });

      if (logements.length < 2) {
        return {
          intent,
          entities: safeEntities,
          error: "TWO_LOGEMENTS_REQUIRED",
        };
      }

      const [a, b] = logements.map((item) => toPublicLogement(item, true));
      const comparison = compareLogementPair(a, b);
      return {
        intent,
        entities: safeEntities,
        data: { comparison },
      };
    }
    default:
      return {
        intent: "general",
        entities: safeEntities,
        data: {},
      };
  }
};

const generateResponse = ({ intent, actionResult }) => {
  if (actionResult.error === "LOGEMENT_ID_REQUIRED") {
    return "J’ai besoin de l’ID du logement pour continuer. Envoie-moi par exemple: réserve logement 12.";
  }
  if (actionResult.error === "RESERVATION_ID_REQUIRED") {
    return "Je peux t’aider à annuler sans ID. Dis-moi juste quelle réservation annuler.";
  }
  if (actionResult.error === "NO_ACTIVE_BOOKINGS") {
    return "Tu n’as pas de réservation active à annuler.";
  }
  if (actionResult.error === "LOGEMENT_NOT_FOUND") {
    return "Je n’ai pas trouvé ce logement ou il n’est pas approuvé.";
  }
  if (actionResult.error === "LOGEMENT_UNAVAILABLE") {
    return "Ce logement n’est pas disponible sur cette période.";
  }
  if (actionResult.error === "BOOKING_ALREADY_EXISTS") {
    return "Tu as déjà une réservation active pour ce logement.";
  }
  if (actionResult.error === "LOGEMENT_ALREADY_RESERVED") {
    return "Ce logement a déjà une réservation active. Choisis un autre logement ou d'autres dates.";
  }
  if (actionResult.error === "RESERVATION_NOT_FOUND_OR_FORBIDDEN") {
    return "Je ne peux annuler que tes propres réservations.";
  }
  if (actionResult.error === "RESERVATION_ALREADY_CANCELLED") {
    return "Cette réservation est déjà annulée.";
  }
  if (actionResult.error === "TWO_LOGEMENTS_REQUIRED") {
    return "Pour comparer, envoie 2 IDs logement. Exemple: compare logements 12 et 18.";
  }

  if (intent === "search_logements") {
    const count = actionResult.data?.count || 0;
    const city = actionResult.entities?.city ? ` à ${actionResult.entities.city}` : "";
    const budget = actionResult.entities?.maxPrice ? ` sous ${actionResult.entities.maxPrice} TND` : "";
    const type = actionResult.entities?.type ? `${actionResult.entities.type}s` : "logements";
    return count > 0
      ? `J’ai trouvé ${count} ${type}${city}${budget}.`
      : "Je n’ai trouvé aucun logement avec ces critères. On élargit un peu le budget ou la ville ?";
  }

  if (intent === "get_logement_details") {
    const logement = actionResult.data?.logement;
    return `Détails logement: ${logement?.title || "N/A"}, ${logement?.city || "ville N/A"}, ${logement?.price || "N/A"} TND.`;
  }

  if (intent === "check_logement_availability") {
    return actionResult.data?.availability?.available
      ? "Ce logement est disponible. Tu veux confirmer la réservation ?"
      : "Ce logement est indisponible pour le moment.";
  }

  if (intent === "create_booking") {
    if (actionResult.requiresConfirmation) {
      return "Ce logement est disponible. Tu confirmes la réservation ?";
    }
    return "Réservation créée avec succès.";
  }

  if (intent === "cancel_booking") {
    if (Array.isArray(actionResult.options) && actionResult.options.length > 0) {
      return "Choisis la réservation à annuler.";
    }
    if (actionResult.requiresConfirmation) {
      const title = actionResult.data?.reservation?.logement?.title;
      return title
        ? `Tu veux annuler la réservation pour "${title}" ?`
        : "Tu veux confirmer l’annulation de cette réservation ?";
    }
    return "Réservation annulée avec succès.";
  }

  if (intent === "read_my_bookings") {
    const count = actionResult.data?.reservations?.length || 0;
    return count > 0
      ? `J’ai trouvé ${count} réservation(s) pour ton compte.`
      : "Tu n’as pas de réservation pour le moment.";
  }

  if (intent === "recommend_logements") {
    const count = actionResult.data?.count || 0;
    return count > 0
      ? `Je te recommande ${count} logement(s) bien adaptés à ton besoin.`
      : "Je n’ai pas encore de recommandation avec ces critères.";
  }

  if (intent === "compare_logements") {
    const winner = actionResult.data?.comparison?.winner;
    return winner
      ? `Comparaison faite. Le meilleur choix ici est "${winner.title}".`
      : "Je n’ai pas pu finaliser la comparaison.";
  }

  return "Je suis prêt à t’aider: recherche, réservation, annulation, ou comparaison.";
};

module.exports = {
  async chat(user, data = {}) {
    const request = (data.message || data.question || "").trim();
    if (!request) throw new Error("Message utilisateur requis");

    const userId = Number(user.id);
    const pendingBooking = bookingConfirmations.get(userId);
    if (pendingBooking && Date.now() - pendingBooking.createdAt > BOOKING_CONFIRMATION_TTL_MS) {
      bookingConfirmations.delete(userId);
    }
    const pendingCancel = cancelConfirmations.get(userId);
    if (pendingCancel && Date.now() - pendingCancel.createdAt > BOOKING_CONFIRMATION_TTL_MS) {
      cancelConfirmations.delete(userId);
    }

    const entities = parseEntitiesFromChat(request, data);
    const intent = detectIntentSmartStay(request, entities, userId);

    const actionResult = await executeAction({
      user,
      intent,
      entities,
      message: request,
    });

    const answer = generateResponse({
      intent: actionResult.intent,
      actionResult,
    });

    return {
      message: "Réponse générée par l'agent IA",
      data: {
        answer,
        intent: actionResult.intent,
        entities: actionResult.entities,
        requiresConfirmation: Boolean(actionResult.requiresConfirmation),
        action: actionResult.action || null,
        options: actionResult.options || actionResult.data?.options || [],
        context: {
          logements: actionResult.data?.logements || [],
          reservations: actionResult.data?.reservations || [],
          comparison: actionResult.data?.comparison || null,
          reservation: actionResult.data?.reservation || null,
          logement: actionResult.data?.logement || null,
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

