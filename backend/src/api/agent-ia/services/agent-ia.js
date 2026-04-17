"use strict";

const notificationService = require("../../notification/services/notification");

const getGeminiApiKey = () => process.env.GEMINI_API_KEY;
const getGeminiModel = () => process.env.GEMINI_MODEL || "gemini-1.5-flash";
const getGeminiApiUrl = () =>
  process.env.GEMINI_API_URL ||
  `https://generativelanguage.googleapis.com/v1beta/models/${getGeminiModel()}:generateContent`;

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

const defaultGeminiFallback = async (context) => {
  return `Je ne peux pas accéder à Gemini en ce moment. Voici un résumé rapide basé sur vos données : ${context}`;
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

const callGemini = async (prompt) => {
  const geminiApiKey = getGeminiApiKey();

  if (!geminiApiKey) {
    return "Gemini n'est pas configuré. Veuillez définir GEMINI_API_KEY pour activer l'IA.";
  }

  try {
    const response = await fetch(`${getGeminiApiUrl()}?key=${geminiApiKey}`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        contents: [
          {
            parts: [{ text: prompt }],
          },
        ],
        generationConfig: {
          temperature: 0.7,
          maxOutputTokens: 512,
        },
      }),
    });

    if (!response.ok) {
      const text = await response.text();
      throw new Error(`Gemini erreur ${response.status}: ${text}`);
    }

    const data = await response.json();

    const text =
      data?.candidates?.[0]?.content?.parts
        ?.map((part) => part?.text || "")
        .join(" ")
        .trim() || "";

    if (text) {
      return text;
    }

    return `Gemini a renvoyé une réponse non standard : ${JSON.stringify(data)}`;
  } catch (error) {
    strapi.log.error("Erreur Gemini IA", error);
    return defaultGeminiFallback(prompt);
  }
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

const findLogementRecommendations = async (profile) => {
  const preferences = normalizePreferences(profile);
  const where = buildRecommendationQuery(preferences);

  const logements = await strapi.db.query("api::logement.logement").findMany({
    where,
    populate: ["images", "owner"],
    limit: 10,
    orderBy: { price: "asc" },
  });

  return logements.map(formatLogement).filter(Boolean);
};

const findMatchingProfiles = async (profile) => {
  const where = { id: { $ne: profile.id } };
  const preferences = normalizePreferences(profile);

  if (preferences.preferredGender) {
    where.gender = preferences.preferredGender;
  }

  if (preferences.smokingAllowed !== null) {
    where.smoking = preferences.smokingAllowed;
  }

  if (preferences.petsAllowed !== null) {
    where.pets = preferences.petsAllowed;
  }

  if (preferences.cleanlinessLevel) {
    where.cleanliness = preferences.cleanlinessLevel;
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

const buildGeminiResponse = async ({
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

  return await callGemini(prompt);
};

module.exports = {
  async chat(user, data = {}) {
    const profile = await getStudentProfile(user.id);
    const preferences = normalizePreferences(profile);
    const logements = await findLogementRecommendations(profile);
    const candidates = await findMatchingProfiles(profile);

    const request = data.message || data.question || "";
    if (!request) {
      throw new Error("Message utilisateur requis");
    }

    const answer = await buildGeminiResponse({
      userProfile: formatStudentProfile(profile),
      preferences,
      logements,
      candidates,
      request,
      instructions:
        "Utilise les logements et profils compatibles pour répondre à la question et proposer les meilleures options.",
    });

    return {
      message: "Réponse générée par l'agent IA",
      data: {
        answer,
        context: { preferences, logements, candidates },
      },
    };
  },

  async recommendations(user) {
    const profile = await getStudentProfile(user.id);
    const preferences = normalizePreferences(profile);
    const logements = await findLogementRecommendations(profile);

    const summary = await buildGeminiResponse({
      userProfile: formatStudentProfile(profile),
      preferences,
      logements,
      request:
        "Fournis une recommandation de logements selon ce profil et explique pourquoi ces logements sont pertinents.",
      instructions:
        "Explique pourquoi chaque logement est adapté aux préférences de l'utilisateur.",
    });

    return {
      message: "Recommandations générées avec succès",
      data: {
        logements,
        summary,
      },
    };
  },

  async matching(user) {
    const profile = await getStudentProfile(user.id);
    const preferences = normalizePreferences(profile);
    const candidates = await findMatchingProfiles(profile);

    const summary = await buildGeminiResponse({
      userProfile: formatStudentProfile(profile),
      preferences,
      candidates,
      request:
        "Présente les profils compatibles et explique pourquoi ils conviennent pour une colocation.",
      instructions:
        "Mets en avant la compatibilité sur le budget, la localisation, les préférences et le style de vie.",
    });

    return {
      message: "Matching généré avec succès",
      data: {
        candidates,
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

    const answer = await buildGeminiResponse({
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

    const answer = await buildGeminiResponse({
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

    const answer = await buildGeminiResponse({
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

    const answer = await buildGeminiResponse({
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
};
