/*
 * - Hédha mokh module assistant: orchestration mta3 parsing, search, scoring, w génération.
 * - Yakhou message user, yfahm el intent, yjib data, w y3awed yrakeb réponse intelligentes.
 * - Ken fama logging/audit, ghlib ykoun hné.
 */
"use strict";

const Anthropic = require("@anthropic-ai/sdk");
const notificationService = require("../../notification/services/notification");
const firebaseAdmin = require("../../../firebase/admin");
const {
  parseUserQuery,
  strictFilterProperties,
  scoreProperty,
  matchRoommate,
  buildNaturalHousingResponse,
} = require("./intent-engine");

let claudeClient = null;
let geminiClient = null;
const GEMINI_DEFAULT_MODEL = "gemini-2.5-flash";
const ASSISTANT_GEMINI_MODEL = "gemini-1.5-flash";
const AGENT_IA_MESSAGE_ENTITY = "api::agent-ia-message.agent-ia-message";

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
const hasGoogleGeminiKey = () => Boolean(process.env.GOOGLE_API_KEY);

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

const RESPONSE_STYLES = {
  FRENCH: "french",
  TN_LATIN: "tunisian_latin",
  TN_ARABIC: "tunisian_arabic",
};

const hasArabicScript = (text = "") => /[\u0600-\u06FF]/.test(String(text || ""));

const buildStyleInstruction = (style) => {
  if (style === RESPONSE_STYLES.TN_ARABIC) {
    return "Réponds uniquement en arabe tunisien (écriture arabe), sans français.";
  }
  if (style === RESPONSE_STYLES.TN_LATIN) {
    return "Réponds uniquement en tunisien latin (Arabizi/Franco), sans arabe script.";
  }
  return "Réponds uniquement en français clair et naturel.";
};

const detectAutoResponseStyle = (message = "") => {
  const raw = String(message || "").trim();
  const lower = normalizeText(raw);
  if (!raw) return RESPONSE_STYLES.FRENCH;
  if (hasArabicScript(raw)) return RESPONSE_STYLES.TN_ARABIC;

  // French detection before Tunisian Latin fallback.
  const frenchPatterns = [
    "je veux",
    "je cherche",
    "avec",
    "un logement",
    "une chambre",
    "appartement",
    "studio",
    "proprietaire",
    "colocataire",
    "bonjour",
    "donne moi",
    "aide moi",
    "pourquoi",
    "lequel",
  ];
  if (frenchPatterns.some((p) => lower.includes(p))) {
    return RESPONSE_STYLES.FRENCH;
  }

  const tunisianWords = [
    "nheb",
    "n7eb",
    "nlawej",
    "nlawj",
    "dar",
    "fi",
    "feha",
    "fih",
    "ta9s",
    "3lech",
    "anehi",
    "5ir",
    "bech",
    "tansa7ni",
    "ktibli",
    "lel",
  ];
  if (tunisianWords.some((p) => lower.includes(p))) {
    return RESPONSE_STYLES.TN_LATIN;
  }
  return RESPONSE_STYLES.FRENCH;
};

const parseLanguageControlFromMessage = (message = "") => {
  const source = String(message || "");
  let cleaned = source;
  let explicitStyle = null;

  const rules = [
    {
      style: RESPONSE_STYLES.FRENCH,
      regex:
        /\b(reponds?|réponds?|jwbni|jawbni|jawbini)\s+(en\s+)?(francais|français|fr)\b/gi,
    },
    {
      style: RESPONSE_STYLES.FRENCH,
      regex: /\b(en\s+francais|en\s+français)\b/gi,
    },
    {
      style: RESPONSE_STYLES.TN_ARABIC,
      regex:
        /\b(ahki|e7ki|ihki|jwbni|jawbni|jawbini|جاوبني|احكي)\s+(en\s+)?(arabe|عربي|بالعربي)\b/gi,
    },
    {
      style: RESPONSE_STYLES.TN_ARABIC,
      regex: /\b(en\s+arabe|جاوبني بالعربي|احكي عربي)\b/gi,
    },
    {
      style: RESPONSE_STYLES.TN_LATIN,
      regex: /\b(jwbni|jawbni|jawbini)\s+(tounsi|tunsi|تونسي)\b/gi,
    },
    {
      style: RESPONSE_STYLES.TN_LATIN,
      regex: /\b(arabizi|franco)\b/gi,
    },
  ];

  for (const rule of rules) {
    if (rule.regex.test(cleaned)) {
      explicitStyle = rule.style;
      cleaned = cleaned.replace(rule.regex, " ");
    }
  }

  cleaned = cleaned.replace(/\s+/g, " ").trim();
  return { explicitStyle, cleanedMessage: cleaned || source.trim() };
};

const detectLanguageOverride = (rawMessage = "") => {
  const { explicitStyle } = parseLanguageControlFromMessage(rawMessage);
  return explicitStyle || null;
};

const removeLanguageOverride = (rawMessage = "") => {
  const { cleanedMessage } = parseLanguageControlFromMessage(rawMessage);
  return String(cleanedMessage || "").trim();
};

const detectResponseStyle = (rawMessage = "", sessionOverride = null) => {
  const override = detectLanguageOverride(rawMessage);
  if (override) return override;
  if (sessionOverride) return sessionOverride;
  return detectAutoResponseStyle(rawMessage);
};

const parseBudgetFromMessage = (message = "") => {
  const lower = normalizeText(message);
  const match =
    lower.match(/(?:moins de|max(?:imum)?|budget(?:\s+max)?)\s*(\d{2,5})/) ||
    lower.match(/(\d{2,5})\s*(?:dt|tnd|dinar|dinars|€|eur)/);
  return match ? Number(match[1]) : null;
};

const HOUSING_INTENT_REGEX =
  /\b(logement|housing|studio|chambre|appartement|maison|dar|sokna|bit|bita|foyer|location|louer|rent|colocation|coloc|colocataire|binome|roommate)\b/;

const SMART_CITY_DICTIONARY_EXTENDED = [
  "jendouba",
  "kef",
  "le kef",
  "sfax",
  "sousse",
  "tunis",
  "siliana",
  "beja",
  "béja",
  "ariana",
  "manouba",
  "monastir",
  "nabeul",
  "bizerte",
  "kairouan",
  "gabes",
  "gafsa",
  "kasserine",
  "zaghouan",
  "tozeur",
];

const extractBudgetRangeFromMessage = (message = "") => {
  const lower = normalizeText(message);
  const between = lower.match(/\b(?:entre|بين)\s*(\d{2,5})\s*(?:et|w|-)\s*(\d{2,5})\b/);
  if (between) {
    const min = Number(between[1]);
    const max = Number(between[2]);
    return { budgetMin: Math.min(min, max), budgetMax: Math.max(min, max) };
  }
  const maxMatch =
    lower.match(/\b(?:max(?:imum)?|moins de|inferieur a|inferieur a|under|ma nefoutech|ma nefoutch|b)\s*(\d{2,5})\b/) ||
    lower.match(/\b(\d{2,5})\s*(?:dt|tnd|dinar|dinars|€|eur)\b/);
  const minMatch = lower.match(/\b(?:min(?:imum)?|plus de|au moins)\s*(\d{2,5})\b/);
  return {
    budgetMin: minMatch ? Number(minMatch[1]) : null,
    budgetMax: maxMatch ? Number(maxMatch[1]) : null,
  };
};

const extractLogementTypeAdvanced = (message = "") => {
  const lower = normalizeText(message);
  if (/\bs\+\s*1\b/.test(lower)) return "s+1";
  if (/\bs\+\s*2\b/.test(lower)) return "s+2";
  if (/\bs\+\s*3\b/.test(lower)) return "s+3";
  if (/\bfoyer\b/.test(lower)) return "foyer";
  if (/\bstudio\b/.test(lower)) return "studio";
  if (/\bchambre\b/.test(lower) || /(غرفة)/.test(message)) return "chambre";
  if (/\bappartement\b/.test(lower) || /\bappart\b/.test(lower) || /(شقة)/.test(message)) {
    return "appartement";
  }
  if (/\bmaison\b/.test(lower) || /\bdar\b/.test(lower) || /(دار|بيت)/.test(message)) return "maison";
  return null;
};

const extractProximityFromMessage = (message = "") => {
  const lower = normalizeText(message);
  const hasProximityTarget =
    /\b(proche fac|pres universite|près université|near university|qrib lel fac|9rib lel fac|9rib lel institut|proche universite|campus|institut)\b/.test(
      lower
    ) || /(قريب|قرب الجامعة|قرب المعهد)/.test(message);
  const kmMatch = lower.match(/\b(?:moins de|max)\s*(\d{1,2})\s*km\b/) || lower.match(/\b(\d{1,2})\s*km\b/);
  return {
    proximityTarget: hasProximityTarget ? "university" : null,
    maxDistanceKm: kmMatch ? Number(kmMatch[1]) : null,
  };
};

const extractAvailabilityFromMessage = (message = "") => {
  const lower = normalizeText(message);
  if (/\b(disponible maintenant|dispo maintenant|now|today|tout de suite|immediat)\b/.test(lower)) {
    return "now";
  }
  return null;
};

const parseHousingTypeFromMessage = (message = "") => {
  const lower = normalizeText(message);
  if (/\b(bit|bita)\b/.test(lower)) return "chambre";
  if (lower.includes("studio")) return "studio";
  if (lower.includes("appartement") || /\bappart\b/.test(lower)) return "appartement";
  if (lower.includes("chambre")) return "chambre";
  if (/\b(dar|maison|sokna)\b/.test(lower)) return "maison";
  if (lower.includes("colocation") || lower.includes("coloc")) return "colocation";
  return null;
};

const RENTAL_INTENT_KEYWORDS = [
  "karya",
  "kerya",
  "kraya",
  "kiri",
  "nekri",
  "nkri",
  "nkre",
  "nheb kerya",
  "nheb kraya",
  "nheb nekri",
  "nheb nkri",
  "louer",
  "location",
  "a louer",
];

const escapeRegex = (value = "") => String(value).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

const hasRentalIntentKeyword = (message = "") => {
  const lower = normalizeText(message);
  return RENTAL_INTENT_KEYWORDS.some((keyword) => {
    const normalizedKeyword = normalizeText(keyword);
    if (!normalizedKeyword) return false;
    if (lower.includes(normalizedKeyword)) return true;
    return new RegExp(`\\b${escapeRegex(normalizedKeyword)}\\b`).test(lower);
  });
};

const hasRentalIntentFromText = (message = "") => {
  return hasRentalIntentKeyword(message);
};

const hasColocationIntentFromText = (message = "") => {
  const lower = normalizeText(message);
  return /\b(binome|binome|nheb binome|nlawej binome|nal9a binome|nlawj 3la binome|partenaire colocation|colocataire|coloc|colocation)\b/.test(
    lower
  );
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

const detectRouterIntent = (message = "") => {
  const lower = normalizeText(message);
  const hasLogement =
    /\b(logement|studio|chambre|appartement|dar|sokna|maison|bit|bita|foyer|location|louer|rent)\b/.test(
      lower
    ) ||
    /(دار|سكن|بيت|شقة|غرفة|كراء|كري)/.test(message) ||
    hasRentalIntentFromText(lower);
  const hasColocation =
    /\b(coloc|compatible|colocation|colocataire|binome)\b/.test(lower) ||
    /(كولكاسيون|كوليكاسيون|كولوك|كولوق)/.test(message) ||
    hasColocationIntentFromText(lower);

  if (hasLogement && hasColocation) {
    return "GENERAL";
  }

  if (hasLogement) {
    return "SEARCH_LOGEMENT";
  }

  if (hasColocation) {
    return "MATCH_COLOCATION";
  }

  return "GENERAL";
};

const conversationMemory = new Map();
const MEMORY_TTL_MS = 30 * 60 * 1000;

const getConversationState = (userId) => {
  const key = String(userId || "");
  const entry = conversationMemory.get(key);
  if (!entry) return null;
  if (Date.now() - Number(entry.updatedAt || 0) > MEMORY_TTL_MS) {
    conversationMemory.delete(key);
    return null;
  }
  return entry;
};

const setConversationState = (userId, patch = {}) => {
  const key = String(userId || "");
  const previous = getConversationState(userId) || {};
  conversationMemory.set(key, {
    ...previous,
    ...patch,
    updatedAt: Date.now(),
  });
};

const clearConversationState = (userId) => {
  const key = String(userId || "");
  const previous = getConversationState(userId);
  if (previous?.languageOverride) {
    conversationMemory.set(key, {
      languageOverride: previous.languageOverride,
      updatedAt: Date.now(),
    });
    return;
  }
  conversationMemory.delete(key);
};

const isShortConfirmation = (message = "") => {
  const normalized = normalizeText(message);
  return ["cv", "ok", "okay", "yes", "oui", "ouais", "daccord", "dac", "yep"].includes(
    normalized
  );
};

const isShortRejection = (message = "") => {
  const normalized = normalizeText(message);
  return ["non", "no", "nope", "nn", "jamais"].includes(normalized);
};

const isShowMatchesRequest = (message = "") => {
  const normalized = normalizeText(message).trim();
  if (!normalized) return false;
  if (["show", "show me", "warini", "وريني", "affiche", "montre"].includes(normalized)) {
    return true;
  }
  return /\b(show|warini|affiche|montre)\b/.test(normalized);
};

const isShortWhyRequest = (message = "") => {
  const normalized = normalizeText(message).trim();
  return ["3lech?", "3lech", "pourquoi?", "pourquoi", "why?", "why"].includes(normalized);
};

const isMatchExplanationRequest = (message = "") => {
  const lower = normalizeText(message);
  return (
    /(tnas7ni|tans7ni|تنصحني|conseil|recommande|recommande|recommande|recommand[ée]|est ce que je dois)/.test(
      lower
    ) ||
    /(3lech compatible m3aya|pourquoi compatible)/.test(lower) ||
    /(ncoloci|ncloci|colocier|colocation).*(m3ah|avec lui)/.test(lower) ||
    /(m3ah|avec lui).*(ncoloci|ncloci|colocier|colocation)/.test(lower)
  );
};

const isContactDraftRequest = (message = "") => {
  const lower = normalizeText(message);
  return (
    /\bektebli message\b/.test(lower) ||
    /\baide moi a contacter\b/.test(lower) ||
    /\bnheb ncontactih\b/.test(lower) ||
    /\bmessage lel colocataire\b/.test(lower) ||
    /\bwrite message\b/.test(lower) ||
    (/\b(message|redige|ecris|write)\b/.test(lower) &&
      /\b(coloc|colocataire|contact)\b/.test(lower))
  );
};

const isDecisionAdviceRequest = (message = "") => {
  const lower = normalizeText(message);
  if (!lower) return false;
  return (
    /\b(3lech|alech|3leh|3lech hedha|3lech 5tart hedha|anehi 5ir|anahi khir|chnowa rayek|chnawa rayek|rayek|tansahni|tansa7ni|bech tansa7ni|behi wala le|nestahelou|najem na5tarou|na5tar anehi|chnoua el choix behi)\b/.test(
      lower
    ) ||
    /\b(pourquoi|pourquoi ce choix|lequel est mieux|quel est le meilleur|tu me conseilles quoi|est ce que tu me le conseilles|ton avis|que penses-tu|lequel choisir|aide-moi a decider)\b/.test(
      lower
    ) ||
    /(علاش|لماذا|شنوة رايك|شنو رأيك|تنصحني|تنصحني بيه|أنهي خير|ايهما افضل|أيهمـا أفضل|نختار شكون|نختار أنهي|باهي ولا لا)/.test(
      message
    )
  );
};

const isMessageWritingRequest = (message = "") => {
  const lower = normalizeText(message);
  if (!lower && !message) return false;
  return (
    /\b(aaweni nktb message|awenni nktb message|nheb nb3ath message|message lel owner|message lel proprietaire|message lel colocateur|message lel colocataire|message lel binome|texte lel owner|chnktiblou|kifach ncontactih|nheb ncontacti owner|nheb ncontacti binome|ktibli message)\b/.test(
      lower
    ) ||
    /\b(aide-moi a ecrire un message|donne-moi un message|message pour proprietaire|message pour owner|message pour colocataire|message pour binome|contacter le proprietaire|contacter le colocataire|texte poli|message formel)\b/.test(
      lower
    ) ||
    /(عاوني نكتب message|نحب نبعت message|رسالة للمالك|رسالة لصاحب الدار|رسالة للpropriétaire|رسالة للbinome|رسالة للcolocataire|كيفاش نكلمو|نحب نcontactih|اكتبلي رسالة)/.test(
      message
    )
  );
};

const isProfileAnalysisRequest = (message = "") => {
  const lower = normalizeText(message);
  return (
    /\bchkoun ana fi colocation\b/.test(lower) ||
    /\banalyse profil\b/.test(lower) ||
    /\bprofile analysis\b/.test(lower) ||
    /\bchnouwa type mte3i\b/.test(lower) ||
    (/\b(analyse|analysis|type)\b/.test(lower) && /\b(profil|profile|colocation|coloc)\b/.test(lower))
  );
};

const buildProfileAnalysisPayload = (profile) => {
  const parsedPreferences = parsePreferencesField(profile?.preferences);

  const lifestyle =
    profile?.preferenceLifestyle ||
    profile?.lifestyle ||
    parsedPreferences?.preferenceLifestyle ||
    parsedPreferences?.lifestyle ||
    parsedPreferences?.lifeStyle ||
    null;

  const preferredGender =
    profile?.preferenceGender ||
    profile?.preferredGender ||
    parsedPreferences?.preferenceGender ||
    parsedPreferences?.preferredGender ||
    null;

  const logementType =
    profile?.preferenceLogementType ||
    profile?.preferredHousingType ||
    profile?.typeDeLogement ||
    parsedPreferences?.preferenceLogementType ||
    parsedPreferences?.preferredHousingType ||
    parsedPreferences?.typeDeLogement ||
    null;

  const smokerValue =
    profile?.preferenceSmoker ??
    profile?.smoker ??
    profile?.smoking ??
    parsedPreferences?.preferenceSmoker ??
    parsedPreferences?.smoker ??
    parsedPreferences?.smoking ??
    parsedPreferences?.smokingAllowed ??
    null;

  const normalizeSmoker = (value) => {
    if (typeof value === "boolean") return value;
    const text = String(value || "").trim().toLowerCase();
    if (!text) return null;
    if (["true", "1", "yes", "oui", "fumeur", "smoker"].includes(text)) return true;
    if (["false", "0", "no", "non", "non fumeur", "nonsmoker", "non-smoker"].includes(text)) {
      return false;
    }
    return null;
  };

  const userContext = {
    lifestyle: lifestyle ? String(lifestyle).trim() : null,
    preferredGender: preferredGender ? String(preferredGender).trim() : null,
    logementType: logementType ? String(logementType).trim() : null,
    smoker: normalizeSmoker(smokerValue),
  };

  console.log("USER PROFILE FOR ANALYSIS:", userContext);

  return userContext;
};

const isProfileAnalysisComplete = (payload = {}) => {
  const hasLifestyle = String(payload.lifestyle || "").trim().length > 0;
  const hasPreferredGender = String(payload.preferredGender || "").trim().length > 0;
  const hasLogementType = String(payload.logementType || "").trim().length > 0;
  const hasSmoker = typeof payload.smoker === "boolean";
  return hasLifestyle || hasPreferredGender || hasLogementType || hasSmoker;
};

const buildMissingProfileFieldsReply = (payload = {}) => {
  const missing = [];
  if (!String(payload.lifestyle || "").trim()) missing.push("lifestyle");
  if (!String(payload.preferredGender || "").trim()) missing.push("preferredGender");
  if (!String(payload.logementType || "").trim()) missing.push("logementType");
  if (typeof payload.smoker !== "boolean") missing.push("smoker");

  if (!missing.length) {
    return "Profil mta3ek جاهز ✅ nجموا نكملو l’analyse.";
  }

  return `Profil mta3ek ناقص شوية 🙏 champs manquants: ${missing.join(", ")}. Kamelhom, وبعدها n3tik analyse واضحة.`;
};

const buildProfileAnalysisReply = (payload = {}) => {
  const lifestyleRaw = String(payload.lifestyle || "").toLowerCase();
  const isCalm =
    /(calme|tranquille|introvert|reserved|pose)/.test(lifestyleRaw);
  const personality = isCalm
    ? "Tu es une personne calme et tu préfères un environnement tranquille."
    : "Tu es une personne sociable et tu préfères une ambiance vivante mais respectueuse.";
  const smokerText = payload.smoker ? "colocataire fumeur compatible" : "colocataire non fumeur";
  const genderText =
    payload.preferredGender && payload.preferredGender !== "any"
      ? `profil ${payload.preferredGender}`
      : "profil ouvert côté genre";

  return [
    "🧠 Personality:",
    personality,
    "🤝 Colocation idéale:",
    `- ${smokerText}`,
    `- ${genderText}`,
    `- même style de vie (${payload.logementType})`,
    "💡 Conseil:",
    "Avant de contacter, vérifie habitudes اليومية (sommeil, invités, rythme) pour éviter les soucis.",
  ].join("\n");
};

const buildProfileAnalysisReplyWithAi = async (
  payload = {},
  responseStyle = RESPONSE_STYLES.FRENCH
) => {
  const fallback = buildProfileAnalysisReply(payload);
  if (!hasClaudeKey() && !hasGeminiKey()) {
    return fallback;
  }
  const prompt = [
    "Tu es assistant SmartStay.",
    `Style de réponse: ${buildStyleInstruction(responseStyle)}`,
    "Analyse ce profil colocation.",
    "Réponse amicale, claire, lisible, max 6 lignes.",
    "Structure STRICTE obligatoire:",
    "🧠 Personality:",
    "1 phrase courte.",
    "🤝 Colocation idéale:",
    "3 bullets max.",
    "💡 Conseil:",
    "1 phrase actionnable.",
    `Données profil JSON: ${JSON.stringify(payload)}`,
    "N'invente pas de données manquantes.",
  ].join("\n");

  try {
    const aiReply = await callLlm(prompt, { maxRetries: 1, timeout: 15000 });
    const clean = String(aiReply || "").trim();
    return clean || fallback;
  } catch (_) {
    return fallback;
  }
};

const detectContactDraftTone = (message = "") => {
  const lower = normalizeText(message);
  if (/\b(formel|professionnel|plus formel)\b/.test(lower)) {
    return "formal";
  }
  if (/\b(casual|simple|friendly|3adi)\b/.test(lower)) {
    return "casual";
  }
  return "friendly";
};

const buildColocContactDraft = (match = {}, tone = "friendly") => {
  const item = normalizeMatchForChat(match);
  const name = String(item.name || "").trim() || "colocataire";
  const score = Number(item.score || 0);
  const reasonFromFactors = Array.isArray(item.positiveFactors)
    ? item.positiveFactors
        .map((f) => (typeof f?.label === "string" ? f.label.trim() : ""))
        .filter(Boolean)
        .slice(0, 1)[0]
    : "";
  const reasonFromText = String(item.reason || "")
    .replace(/^compatible.*?:/i, "")
    .split(/[.,;!\n]/)[0]
    .trim();
  const shortReason = reasonFromFactors || reasonFromText || "profil compatible";

  if (tone === "formal") {
    return `Bonjour ${name}, j’ai vu que notre compatibilité est de ${score}% (${shortReason}). Êtes-vous toujours intéressé(e) pour discuter des détails de colocation ?`;
  }

  if (tone === "casual") {
    return `Salut ${name}, شفت أنو التوافق بيناتنا ${score}% 👌 (${shortReason}). Nheb naaref ken mazelt intéressé(e), w najmou نحكيو plus sur les détails.`;
  }

  return `Salut ${name}, شفت أنو التوافق بيناتنا ${score}% 👌 (${shortReason}). Nheb naaref ken mazelt intéressé(e) باش نحكيو أكثر sur les détails.`;
};

const resolveIntentWithContext = (message, baseIntent, lastQuestionType) => {
  const normalized = normalizeText(message);
  const hasLogement = /\b(logement|studio|chambre|appartement)\b/.test(normalized);
  const hasColocation = /\b(coloc|compatible|colocation)\b/.test(normalized);

  if (isDecisionAdviceRequest(message)) {
    return "DECISION_ADVICE";
  }

  if (isMessageWritingRequest(message) || isContactDraftRequest(message)) {
    return "MESSAGE_WRITING";
  }

  if (isProfileAnalysisRequest(normalized)) {
    return "AFTER_PROFILE_ANALYSIS";
  }

  if (hasLogement && hasColocation) {
    return "GENERAL";
  }

  if (hasLogement) {
    return "SEARCH_LOGEMENT";
  }
  if (hasColocation) {
    return "MATCH_COLOCATION";
  }

  if (isMatchExplanationRequest(normalized)) {
    return "AFTER_MATCH_EXPLAIN";
  }

  if (lastQuestionType === "CHOICE_LOGEMENT_OR_COLOC") {
    if (isShortConfirmation(normalized)) return "GENERAL_CONFIRMATION";
    if (isShortRejection(normalized)) return "GENERAL_REJECTION";
    return "GENERAL_UNCLEAR";
  }

  if (lastQuestionType === "AFTER_MATCH_FOUND") {
    if (isShortConfirmation(normalized) || isShowMatchesRequest(normalized)) {
      return "AFTER_MATCH_FOUND_SHOW";
    }
    if (isShortRejection(normalized)) return "AFTER_MATCH_FOUND_REJECT";
  }

  return baseIntent;
};

const shouldDebugAssistant = () =>
  process.env.NODE_ENV !== "production" || String(process.env.AI_DEBUG || "") === "true";

const logAssistant = (level, payload = {}) => {
  if (!shouldDebugAssistant()) return;
  const safeLevel = ["info", "warn", "error"].includes(level) ? level : "info";
  const entry = {
    scope: "agent-ia.chat",
    ...payload,
  };
  strapi?.log?.[safeLevel]?.(JSON.stringify(entry));
};

const buildRuleBasedFallbackReply = ({ intent, logements = [], matches = [] }) => {
  if (intent === "SEARCH_LOGEMENT" || intent === "SEARCH_LOGEMENT_SMART") {
    if (logements.length > 0) {
      return `J'ai trouvé ${logements.length} logement(s) correspondant à ta demande.`;
    }
    return "Je n’ai pas trouvé exactement ce que tu cherches 😕 on peut élargir budget, zone ou type.";
  }

  if (intent === "MATCH_COLOCATION") {
    if (matches.length > 0) {
      return `J'ai trouvé ${matches.length} profil(s) de colocation compatible(s).`;
    }
    return "Aucun profil compatible pour le moment 😕 on peut ajuster ville, budget ou préférences.";
  }

  return "Nheb n3awnek ✨ dis-moi si tu veux chercher un logement ou une colocation compatible.";
};

const compactLogement = (item = {}) => ({
  id: Number(item.id || 0),
  title: item.title || "Logement",
  city: item.city || item.location || "",
  price: item.price ?? null,
  details: item.details || null,
});

const compactMatch = (item = {}) => ({
  userId: Number(item.userId || 0),
  name: item.name || "Etudiant",
  city: item.city || "",
  budget: item.budget ?? null,
  score: Number(item.score || 0),
  reason: item.reason || "",
  adviceStatus: item.adviceStatus || null,
  adviceText: item.adviceText || null,
});

const computeAdviceFromScore = (scoreRaw) => {
  const score = Number(scoreRaw || 0);
  if (score >= 75) return { adviceStatus: "recommended", adviceText: "✅ Recommandé" };
  if (score >= 50) return { adviceStatus: "caution", adviceText: "⚠️ À discuter" };
  return { adviceStatus: "not_recommended", adviceText: "❌ Non recommandé" };
};

const computeConfidenceFromScore = (scoreRaw) => {
  const score = Number(scoreRaw || 0);
  if (score >= 80) {
    return { confidenceStatus: "high", confidenceLabel: "🔥 Confiance élevée" };
  }
  if (score >= 60) {
    return { confidenceStatus: "medium", confidenceLabel: "👍 Confiance moyenne" };
  }
  return { confidenceStatus: "low", confidenceLabel: "⚠️ Confiance faible" };
};

const normalizeMatchForChat = (item = {}) => {
  const normalized = {
    ...item,
    userId: Number(item.userId || item?.user?.id || 0),
    name: item.name || item?.user?.name || "Etudiant",
    city: item.city || item?.user?.city || "",
    budget: item.budget ?? item?.user?.budget ?? null,
    score: Number(item.score || 0),
    reason: item.reason || "",
    confidenceStatus:
      String(item.confidenceStatus || "").trim() ||
      computeConfidenceFromScore(item.score).confidenceStatus,
    confidenceLabel:
      String(item.confidenceLabel || "").trim() ||
      computeConfidenceFromScore(item.score).confidenceLabel,
  };
  if (normalized.adviceStatus && normalized.adviceText) {
    return normalized;
  }
  return {
    ...normalized,
    ...computeAdviceFromScore(normalized.score),
  };
};

const resolveUserDisplayName = (user = {}, profile = {}) => {
  const fromProfile = String(profile?.prenom || "").trim();
  if (fromProfile) return fromProfile;

  const fromUsername = String(user?.username || "").trim();
  if (fromUsername) {
    return fromUsername.split("@")[0].split(/[.\s_-]/)[0].trim() || fromUsername;
  }

  return "";
};

const buildMatchDecisionReply = (match = {}) => {
  const item = normalizeMatchForChat(match);
  const score = Number(item.score || 0);
  if (score >= 80) {
    return "Oui ✅ ننصحك تبدأ بيه/بها، التوافق قوي برشة.";
  }
  if (score >= 60) {
    return "Oui, ama بحذر ⚠️ التوافق باهي أما يلزمكم تحكيو على التفاصيل.";
  }
  return "Non ❌ ما ننصحكش برشة، التوافق متوسط/ضعيف.";
};

const parseMessageTarget = (message = "", state = {}) => {
  const lower = normalizeText(message);
  if (/\b(owner|proprietaire|propriétaire|malek|sahib dar)\b/.test(lower) || /(مالك|صاحب الدار)/.test(message)) {
    return "owner";
  }
  if (/\b(binome|colocataire|colocateur|roommate)\b/.test(lower) || /(binome|شريك سكن|طالب)/.test(message)) {
    return "binome";
  }
  if (state?.lastSelectedProfile?.target) {
    return state.lastSelectedProfile.target;
  }
  if (Array.isArray(state?.lastRoommateResults) && state.lastRoommateResults.length) {
    return "binome";
  }
  if (Array.isArray(state?.lastLogementResults) && state.lastLogementResults.length) {
    return "owner";
  }
  return null;
};

const buildDecisionAdviceReply = ({
  responseStyle = RESPONSE_STYLES.FRENCH,
  logements = [],
  roommates = [],
}) => {
  if (!logements.length && !roommates.length) {
    return getResponseText(responseStyle, "decisionNoContext");
  }

  if (logements.length) {
    const sorted = [...logements].sort(
      (a, b) => Number(b.globalScore || b.filterMatchScore || b.relevanceScore || 0) - Number(a.globalScore || a.filterMatchScore || a.relevanceScore || 0)
    );
    const best = sorted[0] || {};
    const score = Number(best.globalScore || best.filterMatchScore || best.relevanceScore || 0);
    const matched = Array.isArray(best.matchedFilters) ? best.matchedFilters.filter(Boolean) : [];
    const missing = Array.isArray(best.missingFilters) ? best.missingFilters.filter(Boolean) : [];
    const price = best.price ?? null;
    const city = best.city || best.location || null;
    const rating = best.rating || best.averageRating || null;
    const verified =
      best.isOwnerVerified === true || best.ownerVerified === true || best.verified === true;
    const availability = best.availableNow === true || best.isAvailable === true;

    const bits = [];
    if (matched.length) bits.push(`+ ${matched.slice(0, 3).join(", ")}`);
    if (missing.length) bits.push(`- ${missing.slice(0, 2).join(", ")}`);
    if (price !== null) bits.push(`budget: ${price}`);
    if (city) bits.push(`ville: ${city}`);
    if (rating) bits.push(`rating: ${rating}`);
    if (verified) bits.push("profil vérifié");
    if (availability) bits.push("disponible");

    const visibleLine = bits.length ? bits.join(" | ") : "données limitées visibles";
    if (sorted.length > 1) {
      if (responseStyle === RESPONSE_STYLES.TN_LATIN) {
        return `7asb les données eli mawjoudin, el 1er choix yodhhor a9reb lchroutek (score ${score}). ${visibleLine}. El karar lnihai yeb9a marbout bel budget, localisation w visite.`;
      }
      if (responseStyle === RESPONSE_STYLES.TN_ARABIC) {
        return `حسب المعلومات المتوفرة، الاختيار الأول يظهر أقرب لشروطك (score ${score}). ${visibleLine}. القرار النهائي يبقى مرتبط بالbudget، localisation والvisite.`;
      }
      return `Selon les informations visibles, le 1er choix semble le plus proche de tes critères (score ${score}). ${visibleLine}. La décision finale dépend du budget, de la localisation et de la visite.`;
    }

    if (responseStyle === RESPONSE_STYLES.TN_LATIN) {
      return `7asb les données eli mawjoudin, nansa7ek bih ken budget w localisation yensebouk. ${visibleLine}. Qbal ma ta9arrer, es2el 3al charges, contrat w visite.`;
    }
    if (responseStyle === RESPONSE_STYLES.TN_ARABIC) {
      return `حسب المعلومات المتوفرة، نجم يكون مناسب إذا budget و localisation يناسبوك. ${visibleLine}. قبل ما تقرر، اسأل على charges، contrat و visite.`;
    }
    return `Selon les informations visibles, ce choix peut être intéressant si le budget et la localisation te conviennent. ${visibleLine}. Avant de décider, demande les charges, le contrat et une visite.`;
  }

  const sortedRoommates = [...roommates].sort((a, b) => Number(b.score || b.compatibilityScore || 0) - Number(a.score || a.compatibilityScore || 0));
  const bestRoommate = sortedRoommates[0] || {};
  const rScore = Number(bestRoommate.score || bestRoommate.compatibilityScore || 0);
  const reason = String(bestRoommate.reason || "").trim();
  const line = reason || "données visibles limitées";
  if (responseStyle === RESPONSE_STYLES.TN_LATIN) {
    return `7asb les données eli mawjoudin, a9wa binome score mte3ou ${rScore}. ${line}. 9bal ma ta5tar, tfahemou 3al budget, rythme w règles.`;
  }
  if (responseStyle === RESPONSE_STYLES.TN_ARABIC) {
    return `حسب المعلومات المتوفرة، أفضل binome score متاعو ${rScore}. ${line}. قبل ما تختار، تفاهمو على budget، rythme و règles.`;
  }
  return `Selon les informations visibles, le meilleur binôme a un score de ${rScore}. ${line}. Avant de décider, clarifiez le budget, le rythme de vie et les règles de colocation.`;
};

const buildMessageWritingReply = ({ responseStyle = RESPONSE_STYLES.FRENCH, message = "", state = {} }) => {
  const target = parseMessageTarget(message, state);
  if (!target) return getResponseText(responseStyle, "messageAskTarget");
  if (target === "binome") return getResponseText(responseStyle, "messageBinome");
  return getResponseText(responseStyle, "messageOwner");
};

const buildTopMatchRecommendationFallback = (topMatch = {}, allMatches = [], viewerName = "") => {
  const item = normalizeMatchForChat(topMatch?.userId ? topMatch : allMatches[0] || {});
  const scoreValue = Number(item.score || 0);
  const confidenceLabel =
    scoreValue >= 80
      ? "🔥 Confiance élevée"
      : scoreValue >= 60
      ? "👍 Confiance moyenne"
      : "⚠️ Confiance faible";
  const scoreWording =
    scoreValue >= 80
      ? "score عالي برشة 🔥 ينجم يكون اختيار ممتاز"
      : scoreValue >= 60
      ? "score باهي 👌 و التوافق العام مريح"
      : "score متوسط ⚠️ يلزمك تتأكد قبل ما تقرر";
  const pointsRaw = Array.isArray(item.positiveFactors)
    ? item.positiveFactors
        .map((f) => (typeof f?.label === "string" ? f.label.trim() : ""))
        .filter(Boolean)
        .slice(0, 3)
    : [];
  const shortLabel = (value = "") => {
    const original = String(value || "").trim();
    const lower = original.toLowerCase();
    const detailMatch = original.match(/\(([^)]+)\)\s*$/);
    const detail = detailMatch ? ` (${detailMatch[1]})` : "";
    if (lower.includes("meme ville")) return `نفس المدينة${detail}`;
    if (lower.includes("budget")) return `budget قريب${detail}`;
    if (lower.includes("lifestyle")) return `lifestyle compatible${detail}`;
    if (lower.includes("genre")) return "genre compatible";
    if (lower.includes("fumeur")) return "smoker compatible";
    if (lower.includes("type de logement")) return "type logement compatible";
    return value;
  };
  const compactReasons = pointsRaw.map(shortLabel).slice(0, 3);
  const shortReasons = compactReasons.length
    ? ` (${compactReasons.join("، ")})`
    : " (profil compatible)";
  const namePrefix = String(viewerName || "").trim() ? `${String(viewerName).trim()}، ` : "";
  return `${namePrefix}أفضل match ليك هو ${item.name || "Etudiant"} بنسبة ${scoreValue}% 👌\n${scoreWording}${shortReasons}\n${confidenceLabel}`;
};

const buildTopMatchRecommendation = async (
  topMatch = {},
  allMatches = [],
  viewerName = "",
  responseStyle = RESPONSE_STYLES.FRENCH
) => {
  const fallback = buildTopMatchRecommendationFallback(topMatch, allMatches, viewerName);
  if (!hasClaudeKey() && !hasGeminiKey()) {
    return fallback;
  }

  const item = normalizeMatchForChat(topMatch?.userId ? topMatch : allMatches[0] || {});
  const prompt = [
    "Tu es assistant SmartStay.",
    `Style de réponse: ${buildStyleInstruction(responseStyle)}`,
    "Ecris une recommandation courte (2-3 lignes).",
    "Commence par le meilleur match, puis 2-3 raisons max.",
    "Ton amical, concret.",
    "Ajoute a la fin une ligne de confiance selon le score: >=80 '🔥 Confiance élevée', 60-79 '👍 Confiance moyenne', <60 '⚠️ Confiance faible'.",
    viewerName ? `Le prénom de l'utilisateur est: ${viewerName}` : "Le prénom de l'utilisateur n'est pas disponible.",
    `Top match JSON: ${JSON.stringify(item)}`,
  ].join("\n");

  try {
    const aiReply = await callLlm(prompt, { maxRetries: 1, timeout: 12000 });
    const clean = String(aiReply || "").trim();
    return clean || fallback;
  } catch (_) {
    return fallback;
  }
};

const appendRecommendationFollowUp = (text = "") => {
  const base = String(text || "").trim();
  if (!base) return base;
  if (/تحب نعاونك تبعث message|نشوفولك matches آخرين/i.test(base)) {
    return base;
  }
  return `${base}\nتحب نعاونك تبعث message ولا نشوفولك matches آخرين؟`;
};

const aiAssistantService = async (message, userContext = {}) => {
  const {
    intent = "GENERAL",
    profile = {},
    logements = [],
    matches = [],
    responseStyle = RESPONSE_STYLES.FRENCH,
  } = userContext;

  const fallbackReply = buildRuleBasedFallbackReply({ intent, logements, matches });

  if (!hasGoogleGeminiKey()) {
    return { reply: fallbackReply, aiUsed: false };
  }

  try {
    const client = getGoogleGeminiClient();
    const model = client.getGenerativeModel({ model: ASSISTANT_GEMINI_MODEL });
    strapi?.log?.info?.(
      `[AI_ASSISTANT] Gemini call started model=${ASSISTANT_GEMINI_MODEL} intent=${intent}`
    );

    const systemPrompt =
      "Tu es SmartStay Assistant PRO. " +
      `${buildStyleInstruction(responseStyle)} ` +
      "Sois amical, utile, clair et specialise en logement et colocation etudiante. " +
      "Explique pourquoi les resultats sont pertinents, propose des ameliorations (budget, zone, preferences), " +
      "et termine avec une question de suivi courte.";

    const contextPayload = {
      intent,
      userProfile: {
        budget: profile?.budget ?? null,
        city: profile?.address || profile?.city || null,
        preferences: parsePreferencesField(profile?.preferences),
      },
      logements: logements.slice(0, 5).map(compactLogement),
      matches: matches.slice(0, 5).map(compactMatch),
    };

    const prompt =
      `${systemPrompt}\n\n` +
      `Message utilisateur: ${message}\n\n` +
      `Contexte JSON: ${JSON.stringify(contextPayload)}\n\n` +
      "Regles: reponse courte (max 120 mots), concrete, sans inventer des donnees.";

    const result = await model.generateContent({
      contents: [{ role: "user", parts: [{ text: prompt }] }],
      generationConfig: {
        temperature: 0.5,
        maxOutputTokens: 220,
        topP: 0.9,
      },
    });

    const text = result?.response?.text?.().trim();
    if (!text) {
      return { reply: fallbackReply, aiUsed: false };
    }
    return { reply: text, aiUsed: true };
  } catch (error) {
    strapi.log.warn("Gemini assistant fallback active", error?.message || error);
    if (shouldDebugAssistant()) {
      console.error("[AI_ASSISTANT] Gemini failure, fallback used:", error?.message || error);
    }
    return { reply: fallbackReply, aiUsed: false };
  }
};

const hasMinimumColocationPreferences = (profile) => {
  if (!profile) return false;
  const preferences = parsePreferencesField(profile.preferences);
  const budget = profile?.budget ?? preferences?.budget ?? null;
  const city = profile?.address || profile?.city || preferences?.location || null;
  return budget !== null && String(city || "").trim().length > 0;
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
    where: {
      id: Number(logementId),
      moderationStatus: { $in: APPROVED_STATUSES },
      publicationPaymentStatus: "paid",
    },
    populate: ["images", "owner"],
  });

  if (!logement) {
    throw new Error("Logement introuvable");
  }

  return logement;
};

const buildRecommendationQuery = (preferences) => {
  const andFilters = [
    { moderationStatus: { $in: APPROVED_STATUSES } },
    { publicationPaymentStatus: "paid" },
  ];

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

const cleanFirestoreDocumentId = (value, fallback = "default") => {
  const text = String(value || fallback || "").trim() || fallback;
  return text.replace(/[\/\\]/g, "_").slice(0, 180);
};

const createInteractionId = () => {
  const suffix = Math.random().toString(36).slice(2, 8);
  return `agent-${Date.now()}-${suffix}`;
};

const collectIds = (items, keys = ["id"]) => {
  if (!Array.isArray(items)) return [];
  return items
    .map((item) => {
      for (const key of keys) {
        const raw = item?.[key];
        const id = Number(raw);
        if (Number.isFinite(id) && id > 0) return id;
      }
      return null;
    })
    .filter(Boolean);
};

const buildAgentMessageMetadata = ({ data = {}, cleanedRequest, result = {} }) => {
  const responseData = result.data || {};
  const context = responseData.context || {};
  const logements = Array.isArray(result.logements) ? result.logements : context.logements;
  const matches = Array.isArray(result.matches) ? result.matches : context.matches;

  return {
    cleanedMessage: cleanedRequest || null,
    request: {
      logementId: data.logementId ?? null,
      confirmBooking: data.confirmBooking === true,
      confirmAction: data.confirmAction === true,
      hasEntities: Boolean(data.entities && typeof data.entities === "object"),
    },
    results: {
      logementIds: collectIds(logements, ["id", "logementId"]),
      matchUserIds: collectIds(matches, ["userId", "id"]),
      logementsCount: Array.isArray(logements) ? logements.length : 0,
      matchesCount: Array.isArray(matches) ? matches.length : 0,
    },
  };
};

const createAgentIAMessage = async ({
  userId,
  sessionId,
  interactionId,
  clientMessageKey,
  clientTimestamp,
  role,
  text,
  intent,
  effectiveIntent,
  responseStyle,
  aiUsed,
  metadata,
}) => {
  const safeText = String(text || "").trim();
  if (!userId || !safeText) return null;

  if (clientMessageKey) {
    const existing = await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).findOne({
      where: {
        user: Number(userId),
        clientMessageKey,
      },
    });
    if (existing) return existing;
  }

  const payload = {
    user: Number(userId),
    sessionId,
    interactionId,
    clientMessageKey: clientMessageKey || null,
    clientTimestamp: clientTimestamp || null,
    role,
    text: safeText,
    intent: intent || null,
    effectiveIntent: effectiveIntent || null,
    responseStyle: responseStyle || null,
    aiUsed: aiUsed === true,
    metadata: metadata || {},
    syncedToFirestore: false,
  };

  let created = null;
  try {
    if (strapi.entityService && typeof strapi.entityService.create === "function") {
      created = await strapi.entityService.create(AGENT_IA_MESSAGE_ENTITY, {
        data: payload,
      });
    }
  } catch (error) {
    strapi.log?.warn?.("entityService agent IA message create failed", error);
  }

  if (!created) {
    created = await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).create({
      data: payload,
    });
  }

  let firestorePath = null;
  let syncedToFirestore = false;

  try {
    const ref = await firebaseAdmin.writeAssistantMessage(
      userId,
      sessionId,
      created.id,
      {
        strapiId: String(created.id),
        userId: Number(userId),
        sessionId,
        interactionId,
        clientMessageKey: clientMessageKey || null,
        clientTimestamp: clientTimestamp || null,
        role,
        text: safeText,
        intent: intent || null,
        effectiveIntent: effectiveIntent || null,
        responseStyle: responseStyle || null,
        aiUsed: aiUsed === true,
        metadata: metadata || {},
        strapiCreatedAt: created.createdAt || new Date().toISOString(),
        createdAt: firebaseAdmin.admin.firestore.FieldValue.serverTimestamp(),
        syncedAt: firebaseAdmin.admin.firestore.FieldValue.serverTimestamp(),
      }
    );
    firestorePath = ref?.path || null;
    syncedToFirestore = Boolean(ref);
  } catch (error) {
    strapi.log?.warn?.("Message agent IA non synchronisé vers Firestore", error);
  }

  if (created?.id && firestorePath) {
    const updatePayload = {
      syncedToFirestore,
      firestorePath,
    };
    try {
      if (strapi.entityService && typeof strapi.entityService.update === "function") {
        await strapi.entityService.update(AGENT_IA_MESSAGE_ENTITY, created.id, {
          data: updatePayload,
        });
      } else {
        await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).update({
          where: { id: created.id },
          data: updatePayload,
        });
      }
    } catch (error) {
      strapi.log?.warn?.("Statut Firestore agent IA non sauvegardé dans Strapi", error);
    }
  }

  strapi.log?.info?.(
    `[AGENT_IA_HISTORY] saved ${role} message ${created?.id || ""} for user ${userId}`
  );
  return created;
};

const persistAgentIAExchange = async ({
  user,
  data = {},
  request,
  cleanedRequest,
  responseStyle,
  result,
}) => {
  try {
    const userId = Number(user?.id);
    if (!userId || !result) return;

    const sessionId = cleanFirestoreDocumentId(
      data.sessionId,
      `user-${userId}`
    );
    const interactionId = createInteractionId();
    const intent = result.intent || result.data?.intent || null;
    const effectiveIntent = result.effectiveIntent || result.data?.intent || intent;
    const aiUsed = result.aiUsed === true || result.data?.aiUsed === true;
    const assistantText = result.reply || result.data?.answer || "";
    const metadata = buildAgentMessageMetadata({
      data,
      cleanedRequest,
      result,
    });

    await createAgentIAMessage({
      userId,
      sessionId,
      interactionId,
      role: "user",
      text: request,
      intent,
      effectiveIntent,
      responseStyle,
      aiUsed: false,
      metadata,
    });

    await createAgentIAMessage({
      userId,
      sessionId,
      interactionId,
      role: "assistant",
      text: assistantText,
      intent,
      effectiveIntent,
      responseStyle,
      aiUsed,
      metadata,
    });
  } catch (error) {
    strapi.log?.warn?.("Historique agent IA non sauvegardé", error);
  }
};

const parseClientTimestamp = (value) => {
  if (!value) return null;
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date.toISOString();
};

const normalizeClientRole = (value) => {
  const role = String(value || "").trim().toLowerCase();
  return role === "user" || role === "assistant" ? role : null;
};

const persistClientAgentMessages = async (user, data = {}) => {
  const userId = Number(user?.id);
  if (!userId) throw new Error("Utilisateur requis");

  const rawMessages = Array.isArray(data.messages)
    ? data.messages
    : data.message
    ? [data.message]
    : [];
  if (!rawMessages.length) return { saved: 0 };

  const sessionId = cleanFirestoreDocumentId(
    data.sessionId || rawMessages[0]?.sessionId,
    `user-${userId}`
  );
  let saved = 0;

  for (const raw of rawMessages) {
    const item = raw && typeof raw === "object" ? raw : {};
    const role = normalizeClientRole(item.role);
    const text = String(item.text || "").trim();
    if (!role || !text) continue;

    const clientMessageKey = String(item.clientMessageKey || "").trim() || null;
    const interactionId = cleanFirestoreDocumentId(
      item.interactionId || clientMessageKey || createInteractionId(),
      createInteractionId()
    );

    const created = await createAgentIAMessage({
      userId,
      sessionId,
      interactionId,
      clientMessageKey,
      clientTimestamp: parseClientTimestamp(item.timestamp || item.clientTimestamp),
      role,
      text,
      intent: item.intent || null,
      effectiveIntent: item.effectiveIntent || item.intent || null,
      responseStyle: item.responseStyle || item.language || null,
      aiUsed: item.aiUsed === true,
      metadata: {
        ...(item.metadata && typeof item.metadata === "object" ? item.metadata : {}),
        source: "flutter_display_history",
      },
    });

    if (created) saved += 1;
  }

  return { saved };
};

const toFirestoreIsoDate = (value) => {
  if (!value) return null;
  const date = value instanceof Date ? value : new Date(value);
  return Number.isNaN(date.getTime()) ? String(value) : date.toISOString();
};

const normalizeResyncBatchSize = (value, fallback = 100) => {
  const number = Number(value);
  if (!Number.isFinite(number)) return fallback;
  return Math.min(Math.max(Math.trunc(number), 1), 500);
};

const buildAgentIAMessageFirestorePayload = (message, userId, sessionId) => {
  const clientTimestamp = toFirestoreIsoDate(message.clientTimestamp);
  const createdAt = toFirestoreIsoDate(message.createdAt);

  return {
    strapiId: String(message.id),
    userId: Number(userId),
    sessionId,
    interactionId: message.interactionId || null,
    clientMessageKey: message.clientMessageKey || null,
    clientTimestamp,
    role: message.role,
    text: String(message.text || "").trim(),
    intent: message.intent || null,
    effectiveIntent: message.effectiveIntent || null,
    responseStyle: message.responseStyle || null,
    aiUsed: message.aiUsed === true,
    metadata: message.metadata && typeof message.metadata === "object"
      ? message.metadata
      : {},
    strapiCreatedAt: createdAt,
    strapiUpdatedAt: toFirestoreIsoDate(message.updatedAt),
    createdAt: clientTimestamp || createdAt,
    syncedAt: firebaseAdmin.admin.firestore.FieldValue.serverTimestamp(),
  };
};

const updateAgentIAMessageFirestoreStatus = async (messageId, payload) => {
  try {
    if (strapi.entityService && typeof strapi.entityService.update === "function") {
      await strapi.entityService.update(AGENT_IA_MESSAGE_ENTITY, messageId, {
        data: payload,
      });
      return;
    }

    await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).update({
      where: { id: messageId },
      data: payload,
    });
  } catch (error) {
    strapi.log?.warn?.("Statut Firestore agent IA non sauvegardé dans Strapi", error);
  }
};

const resyncAgentIAMessagesToFirestore = async (options = {}) => {
  const batchSize = normalizeResyncBatchSize(options.batchSize);
  const dryRun = options.dryRun === true;
  const logger = options.logger || strapi.log || console;
  const stats = {
    dryRun,
    messages: { total: 0, synced: 0, failed: 0, skipped: 0 },
  };

  const messageTotal = await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).count();
  for (let start = 0; start < messageTotal; start += batchSize) {
    const messages = await strapi.db.query(AGENT_IA_MESSAGE_ENTITY).findMany({
      populate: ["user"],
      orderBy: { id: "asc" },
      start,
      limit: batchSize,
    });

    for (const message of messages) {
      stats.messages.total += 1;
      const userId = Number(message.user?.id || message.user || 0);
      const text = String(message.text || "").trim();
      if (!message.id || !userId || !text) {
        stats.messages.skipped += 1;
        continue;
      }

      const sessionId = cleanFirestoreDocumentId(
        message.sessionId,
        `user-${userId}`
      );

      if (dryRun) {
        stats.messages.synced += 1;
        continue;
      }

      try {
        const ref = await firebaseAdmin.writeAssistantMessage(
          userId,
          sessionId,
          message.id,
          buildAgentIAMessageFirestorePayload(message, userId, sessionId)
        );
        await updateAgentIAMessageFirestoreStatus(message.id, {
          syncedToFirestore: Boolean(ref),
          firestorePath: ref?.path || null,
        });
        stats.messages.synced += 1;
      } catch (error) {
        stats.messages.failed += 1;
        logger?.warn?.(
          `[FIRESTORE_RESYNC] message agent IA ${message.id} non synchronise`,
          error
        );
      }
    }

    logger?.info?.(
      `[FIRESTORE_RESYNC] agent IA messages ${Math.min(
        start + messages.length,
        messageTotal
      )}/${messageTotal}`
    );
  }

  return stats;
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

const LOCATION_ALIAS_MAP = {
  france: "France",
  paris: "Paris",
  italy: "Italy",
  italie: "Italy",
  tunis: "Tunis",
  tunisie: "Tunisie",
};

const TUNISIA_LOCATION_ALIASES = new Set(
  [
    "tunisie",
    "tunisie",
    "tunisia",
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
  ].map((item) => normalizeText(item))
);

const extractLocationFromMessage = (message = "") => {
  const normalized = normalizeText(message);
  const directAlias = Object.keys(LOCATION_ALIAS_MAP).find((key) =>
    new RegExp(`\\b${key}\\b`).test(normalized)
  );
  if (directAlias) {
    const location = LOCATION_ALIAS_MAP[directAlias];
    console.log("LOCATION DETECTED:", location);
    return { value: location, detected: true };
  }

  const byPreposition = normalized.match(/\b(?:fi|f|a|à|in)\s+([a-z][a-z-]{1,30})\b/);
  if (byPreposition && byPreposition[1]) {
    const token = byPreposition[1].trim();
    const mapped = LOCATION_ALIAS_MAP[token] || token.charAt(0).toUpperCase() + token.slice(1);
    console.log("LOCATION DETECTED:", mapped);
    return { value: mapped, detected: true };
  }

  return { value: null, detected: false };
};

const hasHousingDomainIntent = (message = "") => {
  const lower = normalizeText(message);
  return (
    /\b(logement|studio|appartement|chambre|bit|bita|dar|sokna|maison|foyer|location|louer|rent|coloc|colocation|colocataire|binome|match|compatible|profil|owner|proprietaire|reservation|reserver|ncoloci|ncoloc)\b/.test(
      lower
    ) ||
    /(دار|سكن|بيت|شقة|غرفة|كراء|كري|كولكاسيون|كوليكاسيون|كولوك|كولوق)/.test(message) ||
    hasRentalIntentFromText(lower) ||
    hasColocationIntentFromText(lower)
  );
};

const isOutOfCountryLocationRequest = (message = "") => {
  const lower = normalizeText(message);
  if (
    !/\b(logement|studio|appartement|chambre|bit|bita|dar|sokna|maison|coloc|colocation)\b/.test(
      lower
    ) &&
    !hasRentalIntentFromText(lower)
  ) {
    return false;
  }
  const locationExtraction = extractLocationFromMessage(message);
  if (!locationExtraction.detected || !locationExtraction.value) return false;
  const normalizedLocation = normalizeText(locationExtraction.value);
  return !TUNISIA_LOCATION_ALIASES.has(normalizedLocation);
};

const isOutOfScopeRequest = (message = "") => {
  const lower = normalizeText(message);
  if (!lower) return false;
  if (/^(salut|slt|hello|bonjour|hi|hey)\b/.test(lower)) return false;
  if (isWeatherRequest(lower)) return true;
  if (isMatchExplanationRequest(lower) || isShortWhyRequest(lower) || isContactDraftRequest(lower)) {
    return false;
  }
  if (hasHousingDomainIntent(lower)) return false;
  if (
    /\b(ntayeb|tayeb|recette|cuisine|mekla|makla|nheb mekla|net3acha|netghada|breakfast|lunch|dinner|pizza|couscous|sandwitch|sandwich|restaurant|cafe|café|sport|film|musique|cours|resume|résumé|traduction|medecine|médecine|voyage|calcul)\b/.test(
      lower
    )
  ) {
    return true;
  }
  return /\?$/.test(message.trim());
};

const isHardOutOfScopeRequest = (message = "") => {
  const lower = normalizeText(message);
  if (!lower) return false;
  if (isWeatherRequest(message)) return true;
  if (
    /\b(nekel|manger|restaurant|recette|cuisine|mekla|makla|naكل|ناكل)\b/.test(lower) ||
    /\b(acheter|achat|telephone|phone|nchri|نشري)\b/.test(lower) ||
    /\b(9raya|devoir|exercice|etude|etude|cours)\b/.test(lower)
  ) {
    // Keep in scope if clearly housing-near-university
    if (hasHousingDomainIntent(message) || /\b(proche fac|pres universite|near university|qrib lel fac)\b/.test(lower)) {
      return false;
    }
    return true;
  }
  return false;
};

const isGreetingRequest = (message = "") => {
  const lower = normalizeText(message).trim();
  if (!lower) return false;
  return /^(hello|hi|hey|slm|salam|aaslema|ahla|bonjour|bonsoir)\b/.test(lower);
};

const isUnsupportedHousingRequest = (message = "") => {
  const lower = normalizeText(message);
  return /\b(nechri|acheter|achat|buy|vendre|vente)\b.*\b(dar|maison|house|appartement)\b/.test(
    lower
  );
};

const getResponseText = (responseStyle = RESPONSE_STYLES.FRENCH, key, params = {}) => {
  const FILTERS = params.filters || "Parking";
  const CITY = params.city || "cette ville";
  const texts = {
    [RESPONSE_STYLES.FRENCH]: {
      outOfScope:
        "Je suis spécialisé uniquement dans la recherche de logement étudiant et la colocation. Je peux t’aider à trouver un logement, un binôme ou filtrer selon le budget, la ville et les équipements.",
      weatherOutOfScope:
        "Je suis spécialisé uniquement dans la recherche de logement étudiant et la colocation. Je peux t’aider à trouver un logement, un binôme ou filtrer selon le budget, la ville et les équipements.",
      greeting:
        "Je suis l’assistant SmartStay. Je peux t’aider à trouver un logement étudiant, un binôme, ou filtrer selon le budget, la ville et les équipements.",
      unsupportedHousing:
        "SmartStay est dédié à la location étudiante et à la colocation. Je peux t’aider à chercher un logement à louer ou un colocataire compatible.",
      outOfCountry:
        "Je peux t’aider uniquement pour des logements en Tunisie pour le moment. Donne-moi une ville en Tunisie et ton budget.",
      unknown: "Je n’ai pas bien compris. Tu veux chercher un logement ou une colocation ?",
      vagueClarification: "Peux-tu préciser ta demande : budget, ville, ou type de logement ?",
      rentalClarification: "Dans quelle ville veux-tu louer, et quel est ton budget ?",
      rentalCityOnly: "Dans quelle ville veux-tu louer ?",
      filterIntro: `J’ai compris 👌 Je cherche un logement avec : ${FILTERS}.`,
      noResult:
        "Je n’ai trouvé aucun logement qui correspond à tous les critères 😕\nJe peux te proposer des résultats proches ou assouplir certains filtres.",
      foundWithCount: `J’ai trouvé ${params.count || 0} logements qui correspondent à ta recherche 👌`,
      noCityNow: `Je n’ai pas de logements disponibles à ${CITY} pour le moment 😕`,
      decisionNoContext:
        "Pour te conseiller correctement, envoie-moi le logement ou le binôme que tu veux évaluer.",
      messageAskTarget: "Message pour le propriétaire ou pour le binôme ?",
      messageOwner:
        "Bonjour, je suis intéressé(e) par votre logement. Est-il toujours disponible ? Pourriez-vous me donner plus de détails sur le loyer, les charges et la possibilité d’organiser une visite ? Merci.",
      messageBinome:
        "Salut, je cherche un binôme pour une colocation. J’aimerais connaître ton budget, ton rythme de vie et les règles que tu préfères pour partager le logement.",
    },
    [RESPONSE_STYLES.TN_LATIN]: {
      outOfScope:
        "Ena spécialisé ken fi recherche logement étudiant w colocation. Najem n3awnek tal9a logement, binome, wala nfiltrilek حسب budget, ville w équipements.",
      weatherOutOfScope:
        "Ena spécialisé ken fi recherche logement étudiant w colocation. Najem n3awnek tal9a logement, binome, wala nfiltrilek حسب budget, ville w équipements.",
      greeting:
        "Ahla, ena assistant SmartStay. Najem n3awnek tal9a logement étudiant, binome, wala nfiltrilek hasb budget, ville w équipements.",
      unsupportedHousing:
        "SmartStay mخصص ken lel location étudiante w colocation. Najem n3awnek tal9a logement lel kerya wala colocataire compatible.",
      outOfCountry:
        "Najem n3awnek ken fi logements fi Tounes taw. 9olli ville fi Tounes w budget mte3ek.",
      unknown: "Ma fhemtch bel behi. T7eb tal9a logement wala colocation?",
      vagueClarification: "Waddhahli akther: budget wala ville?",
      rentalClarification: "Bahi 👌 fi أي ville t7eb تكري؟ w chnowa budget mte3ek؟",
      rentalCityOnly: "Fi أي ville t7eb تكري؟",
      filterIntro: `Fhemtek 👌 Nlawjlek 3la logement fih: ${FILTERS}.`,
      noResult:
        "Ma l9itech logement ymatchi kol chroutek 😕\nNajem nwarik résultats qrab wala nkhafou chwaya fel filtres.",
      foundWithCount: `L9itlik ${params.count || 0} logements yensebk 👌`,
      noCityNow: `Ma aandich logements fi ${CITY} taw 😕`,
      decisionNoContext:
        "Bech nansa7ek mli7, ab3athli logement wala binome eli t7eb na9يمه.",
      messageAskTarget: "Message lel owner wala lel binome?",
      messageOwner:
        "Bonjour, ena intéressé(e) bel logement mte3ek. Mazel disponible? Tnajem taatini détails 3al loyer, charges w possibilité naamlou visite? Merci.",
      messageBinome:
        "Salut, ena nlawj 3la binome lel colocation. Nheb naaref akther 3la budget mte3ek, rythme mte3ek w les règles eli t7ebhom fel logement.",
    },
    [RESPONSE_STYLES.TN_ARABIC]: {
      outOfScope:
        "أنا مخصّص كان للبحث على logement étudiant و colocation. نجم نعاونك تلقى logement، binome، ولا نفلترلك حسب budget، ville و équipements.",
      weatherOutOfScope:
        "أنا مخصّص كان للبحث على logement étudiant و colocation. نجم نعاونك تلقى logement، binome، ولا نفلترلك حسب budget، ville و équipements.",
      greeting:
        "أهلا، أنا assistant SmartStay. نجم نعاونك تلقى logement étudiant، binome، ولا نفلترلك حسب budget، ville و équipements.",
      unsupportedHousing:
        "SmartStay مخصص كان للكراء étudiant و colocation. نجم نعاونك تلقى logement للكراء ولا colocataire compatible.",
      outOfCountry:
        "نجم نعاونك كان في logements في تونس توّا. قولي ville في تونس وشنوة budget متاعك.",
      unknown: "ما فهمتش بالضبط. تحب تلقى logement ولا colocation؟",
      vagueClarification: "وضحلي أكثر: budget ولا ville؟",
      rentalClarification: "باهي 👌 في أي ville تحب تكري؟ وشنوة budget متاعك؟",
      rentalCityOnly: "في أي ville تحب تكري؟",
      filterIntro: `فهمتك 👌 نلوجلك على logement فيه: ${FILTERS}.`,
      noResult:
        "ما لقيتش logement مطابق لكل الشروط 😕\nنجم نوريك نتائج قريبة ولا نخففو شوية في filtres.",
      foundWithCount: `لقيتلك ${params.count || 0} logements يناسبوك 👌`,
      noCityNow: `ما عنديش logements في ${CITY} توّا 😕`,
      decisionNoContext:
        "باش ننصحك مليح، ابعثلي الlogement ولا الbinome اللي تحبني نقيّمو.",
      messageAskTarget: "Message للowner ولا للbinome؟",
      messageOwner:
        "Bonjour، أنا مهتم/ة بالlogement متاعك. مازال disponible؟ تنجم تعطيني تفاصيل أكثر على loyer، charges وإمكانية نعمل visite؟ شكراً.",
      messageBinome:
        "Salut، أنا نلوج على binome للcolocation. نحب نعرف أكثر على budget متاعك، rythme متاعك والrègles اللي تحبهم في logement.",
    },
  };
  const styleBucket = texts[responseStyle] || texts[RESPONSE_STYLES.FRENCH];
  return styleBucket[key] || texts[RESPONSE_STYLES.FRENCH][key] || "";
};

const containsCjkOrKoreanText = (text = "") =>
  /[\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uac00-\ud7af]/.test(String(text));

const isDomainRelatedAssistantResponse = (text = "") => {
  const lower = normalizeText(String(text));
  if (!lower) return false;
  return /\b(logement|coloc|colocation|binome|binome|roommate|owner|proprietaire|proprietaire|loyer|charges|visite|budget|ville|equipement|equipements|filtre|filtres|parking|wifi|clim|climatisation|disponible|localisation|contrat|profil|etudiant)\b/.test(
    lower
  );
};

const sanitizeAssistantResponse = (response, responseStyle = RESPONSE_STYLES.FRENCH) => {
  const safeFallback = getResponseText(responseStyle, "outOfScope");
  const text = String(response || "").trim();
  if (!text) {
    return safeFallback;
  }
  if (containsCjkOrKoreanText(text)) {
    return safeFallback;
  }
  if (!isDomainRelatedAssistantResponse(text)) {
    return safeFallback;
  }
  return text;
};

const isWeatherRequest = (message = "") => {
  const lower = normalizeText(message);
  return /\b(ta9s|meteo|meteo|météo|weather|pluie|temperature|température|s5ana|sakhana|bard|taks|طقس|سخانة|برد)\b/.test(
    lower
  );
};

const hasStrongSmartStaySignal = (message = "") => {
  const lower = normalizeText(message);
  return (
    hasHousingDomainIntent(lower) ||
    isOutOfScopeRequest(lower) ||
    isOutOfCountryLocationRequest(lower) ||
    isUnsupportedHousingRequest(lower) ||
    isGreetingRequest(lower) ||
    isMatchExplanationRequest(lower) ||
    isDecisionAdviceRequest(message) ||
    isMessageWritingRequest(message) ||
    isContactDraftRequest(lower) ||
    isProfileAnalysisRequest(lower)
  );
};

const isUnknownRequest = (message = "", lastQuestionType = null) => {
  const lower = normalizeText(message).trim();
  if (!lower) return false;
  if (lastQuestionType) return false;
  if (detectRouterIntent(message) !== "GENERAL") return false;
  if (hasRentalIntentKeyword(lower)) return false;
  if (hasStrongSmartStaySignal(lower)) return false;

  const tokenCount = lower.split(/\s+/).filter(Boolean).length;
  const tinyNoise = /^(hh+|hhh+|lol+|ok+|yes|no|nhebek)$/.test(lower);
  return tokenCount <= 2 || tinyNoise;
};

const smartTypeFromText = (message = "") => {
  const lower = normalizeText(message);
  if (lower.includes("studio")) return "studio";
  if (lower.includes("appartement") || lower.includes("apprt")) return "appartement";
  if (lower.includes("colocation") || lower.includes("coloc")) return "colocation";
  if (lower.includes("chambre")) return "chambre";
  return null;
};

const parsePeopleCountFromMessage = (message = "") => {
  const lower = normalizeText(message);
  const match =
    lower.match(/\b(?:pour|l)\s*(\d{1,2})\s*(?:personne|personnes|pers)\b/) ||
    lower.match(/\b(\d{1,2})\s*(?:personne|personnes|pers)\b/);
  if (!match) return null;
  const value = Number(match[1]);
  return Number.isFinite(value) && value > 0 ? value : null;
};

const parseAmenitiesFromMessage = (message = "") => {
  const lower = normalizeText(message);
  const amenities = [];
  const houseRules = [];
  const negativeFilters = [];
  const excludedFilters = [];

  const addAmenity = (label) => {
    if (!amenities.includes(label)) amenities.push(label);
  };
  const addRule = (label) => {
    if (!houseRules.includes(label)) houseRules.push(label);
  };

  if (/\b(wi-?fi|wifi|internet|connexion|net|fibre)\b/.test(lower) || /(انترنت)/.test(message)) {
    addAmenity("WIFI");
  }
  if (/\b(parking|garage|place voiture|stationnement)\b/.test(lower) || /(باركينغ)/.test(message)) {
    addAmenity("Parking");
  }
  if (/\b(ascenseur|lift|elevator)\b/.test(lower) || /(اسانسور)/.test(message)) addAmenity("Ascenseur");
  if (/\b(balcon|terrasse|balcone)\b/.test(lower) || /(بلكون)/.test(message)) addAmenity("Balcon");
  if (/\b(meuble|meublee|meublees|meublee|furnished|ferchi)\b/.test(lower) || /(فرش|مفروش)/.test(message)) {
    addAmenity("Meuble");
  }
  if (/\b(cuisine equipee|cuisine equipe|cuisine équipée|cuisine|kitchenette|koujina)\b/.test(lower) || /(كوجينة)/.test(message)) {
    addAmenity("Cuisine equipee");
  }
  if (/\b(clim|climatisation|climatise|climatisee|climatisee|climatiseur|klim)\b/.test(lower) || /(مكيف|كليم)/.test(message)) {
    addAmenity("Climatisation");
  }
  if (/\b(chauffage|heater|s5ana|sakhan|chauffage central)\b/.test(lower) || /(سخانة)/.test(message)) {
    addAmenity("Chauffage");
  }
  if (/\b(machine laver|machine a laver|machine à laver|lave-linge|ghassala|laundry)\b/.test(lower) || /(غسالة)/.test(message)) {
    addAmenity("Machine a laver");
  }
  if (/\b(securite|sécurité|securise|securisé|camera|gardien|surveillance)\b/.test(lower)) {
    addAmenity("Securite");
  }

  if (/\b(non fumeur|sans tabac|pas fumeur|sans fumeur|no smoking|ma yda5ench)\b/.test(lower) || /(ما يدخنش)/.test(message)) {
    addRule("Non fumeur");
  }
  if (/\b(pas animaux|pas d'animaux|sans animaux|no pets|animaux non acceptes)\b/.test(lower)) {
    addRule("Pas d'animaux");
  }
  if (/\b(heures calmes|calme|quartier calme|pas de bruit|ma famech djej|sans bruit)\b/.test(lower) || /(هدوء)/.test(message)) {
    addRule("Heures calmes");
  }

  if (/\b(ma nhebch parking|sans parking|no parking)\b/.test(lower)) {
    negativeFilters.push("Parking");
    excludedFilters.push("Parking");
  }
  if (/\b(ma nhebch clim|sans clim|no clim)\b/.test(lower)) {
    negativeFilters.push("Climatisation");
    excludedFilters.push("Climatisation");
  }
  if (/\b(ma nhebch bruit|pas de bruit|sans bruit)\b/.test(lower)) {
    if (!houseRules.includes("Heures calmes")) addRule("Heures calmes");
  }
  if (/\b(ma nhebch logement bla wifi|ma nhebch sans wifi|pas sans wifi)\b/.test(lower)) {
    if (!amenities.includes("WIFI")) addAmenity("WIFI");
  }

  const wantsPetsAllowed = /\b(animaux acceptes|avec animaux|pets allowed)\b/.test(lower);

  return {
    wifi: /\bwifi\b/.test(lower),
    furnished: /\b(meuble|meublee|meublees|meublee|meuble)\b/.test(lower),
    nearUniversity: /\b(proche universite|pres universite|universite)\b/.test(lower),
    transport: /\b(transport|bus|metro)\b/.test(lower),
    calme: /\b(calme|tranquille)\b/.test(lower),
    amenities,
    houseRules,
    negativeFilters,
    excludedFilters,
    wantsPetsAllowed,
  };
};

const parseSortFromMessage = (message = "") => {
  const lower = normalizeText(message);
  if (/\b(moins cher|prix bas|cheap)\b/.test(lower)) return "price_asc";
  if (/\b(plus proche|proche)\b/.test(lower)) return "distance_asc";
  if (/\b(meilleur rating|best rating|mieux note)\b/.test(lower)) return "rating_desc";
  if (/\b(nouveau|recent|recentes)\b/.test(lower)) return "newest";
  return "relevance";
};

const smartCityFromText = (message = "") => {
  const extracted = extractLocationFromMessage(message);
  if (extracted.detected && extracted.value) {
    return extracted.value;
  }

  const lower = normalizeText(message);
  const city = SMART_CITY_DICTIONARY.find((item) => lower.includes(item));
  if (!city) return null;
  return city === "le kef" ? "kef" : city;
};

const summarizeDetectedFilters = (amenities = {}) => {
  const labels = [];
  const amenityLabels = Array.isArray(amenities?.amenities) ? amenities.amenities : [];
  const ruleLabels = Array.isArray(amenities?.houseRules) ? amenities.houseRules : [];
  for (const label of [...amenityLabels, ...ruleLabels]) {
    if (typeof label === "string" && label.trim() && !labels.includes(label.trim())) {
      labels.push(label.trim());
    }
  }
  return labels.slice(0, 3);
};

const extractCityAdvanced = (message = "", fallback = null) => {
  const extracted = extractLocationFromMessage(message);
  if (extracted.detected && extracted.value) return extracted.value;
  const lower = normalizeText(message);
  const found = SMART_CITY_DICTIONARY_EXTENDED.find((c) => lower.includes(normalizeText(c)));
  if (!found) return fallback || null;
  return found === "le kef" ? "Kef" : found.charAt(0).toUpperCase() + found.slice(1);
};

const extractQuartier = (message = "") => {
  const lower = normalizeText(message);
  if (/\b(centre ville|pres fac|proche universite|près université|cité|campus|station)\b/.test(lower)) {
    const match = lower.match(/\b(centre ville|pres fac|proche universite|cité|campus|station)\b/);
    return match ? match[1] : null;
  }
  return null;
};

const extractAdvancedCriteria = (message = "", responseStyle = RESPONSE_STYLES.FRENCH) => {
  const lower = normalizeText(message);
  const amenities = parseAmenitiesFromMessage(message);
  const budget = extractBudgetRangeFromMessage(message);
  const proximity = extractProximityFromMessage(message);
  const city = extractCityAdvanced(message, null);
  const quartier = extractQuartier(message);
  const logementType = extractLogementTypeAdvanced(message) || parseHousingTypeFromMessage(message);
  const hasHousingIntent =
    HOUSING_INTENT_REGEX.test(lower) ||
    hasRentalIntentFromText(lower) ||
    hasHousingDomainIntent(message);
  const hasRoommateIntent = /\b(coloc|colocation|binome|colocataire|roommate)\b/.test(lower);
  const hasWeather = isWeatherRequest(message);
  const hasOnlyAmenitySignal =
    !hasHousingIntent &&
    !city &&
    !logementType &&
    !budget.budgetMax &&
    !budget.budgetMin &&
    (amenities.amenities.length > 0 || amenities.houseRules.length > 0);

  let intent = "vague";
  if (hasWeather || isOutOfScopeRequest(message)) {
    intent = "outOfScope";
  } else if (hasHousingIntent && hasRoommateIntent) {
    intent = "both";
  } else if (hasRoommateIntent) {
    intent = "roommate";
  } else if (hasHousingIntent) {
    intent = "logement";
  } else if (hasOnlyAmenitySignal || city || budget.budgetMax || budget.budgetMin) {
    intent = "vague";
  }

  const roomsMatch = lower.match(/\b(\d{1,2})\s*(?:rooms?|chambres?|pieces?)\b/);
  const sortPreference = parseSortFromMessage(message);
  const availability = extractAvailabilityFromMessage(message);

  return {
    intent,
    city,
    quartier,
    budgetMax: budget.budgetMax,
    budgetMin: budget.budgetMin,
    logementType,
    rooms: roomsMatch ? Number(roomsMatch[1]) : null,
    filters: amenities.amenities,
    negativeFilters: amenities.negativeFilters || [],
    excludedFilters: amenities.excludedFilters || [],
    proximityTarget: proximity.proximityTarget,
    maxDistanceKm: proximity.maxDistanceKm,
    sortPreference,
    availability,
    furnishedPreference: amenities.furnished === true ? "yes" : null,
    responseStyle,
    houseRules: amenities.houseRules,
    nearUniversity: amenities.nearUniversity === true || proximity.proximityTarget === "university",
  };
};

const computeWeightedGlobalScore = (parts = {}) => {
  const baseWeights = {
    filterMatchScore: 0.4,
    budgetMatchScore: 0.25,
    locationMatchScore: 0.2,
    availabilityMatchScore: 0.1,
    ratingMatchScore: 0.05,
  };
  const present = Object.keys(baseWeights).filter((k) => Number.isFinite(Number(parts[k])));
  if (!present.length) return 0;
  const total = present.reduce((s, k) => s + baseWeights[k], 0);
  const normalized = present.reduce((acc, k) => {
    acc[k] = baseWeights[k] / total;
    return acc;
  }, {});
  const score = present.reduce((sum, k) => sum + Number(parts[k]) * normalized[k], 0);
  return Math.max(0, Math.min(100, Math.round(score)));
};

const scoreAndRankLogements = (logements = [], criteria = {}) => {
  const targetCity = normalizeText(criteria.city || "");
  const targetType = normalizeText(criteria.logementType || "");
  const requiredFilters = Array.isArray(criteria.filters) ? criteria.filters : [];
  const excludedFilters = Array.isArray(criteria.excludedFilters) ? criteria.excludedFilters : [];
  const requiredRules = Array.isArray(criteria.houseRules) ? criteria.houseRules : [];
  const baseLogements = targetCity
    ? logements.filter((item) =>
        normalizeText(item.city || item.location || "").includes(targetCity)
      )
    : logements;

  const ranked = baseLogements.map((item) => {
    const amenityTokens = Array.isArray(item.amenities)
      ? item.amenities.map((x) => normalizeText(String(x)))
      : [];
    const ruleTokens = Array.isArray(item.houseRules)
      ? item.houseRules.map((x) => normalizeText(String(x)))
      : [];
    const matchedFilters = [];
    const missingFilters = [];
    for (const f of requiredFilters) {
      const token = normalizeText(f);
      if (amenityTokens.includes(token)) matchedFilters.push(f);
      else missingFilters.push(f);
    }
    for (const r of requiredRules) {
      const token = normalizeText(r);
      if (ruleTokens.includes(token)) matchedFilters.push(r);
      else missingFilters.push(r);
    }
    const excludedPresent = excludedFilters.filter((f) => amenityTokens.includes(normalizeText(f)));
    const price = Number(item.price);
    const budgetMax = Number(criteria.budgetMax);
    const budgetMin = Number(criteria.budgetMin);
    let budgetMatchScore = null;
    const missingCriteria = [];
    if (Number.isFinite(price) && (Number.isFinite(budgetMax) || Number.isFinite(budgetMin))) {
      if (Number.isFinite(budgetMax) && price <= budgetMax) budgetMatchScore = 100;
      else if (Number.isFinite(budgetMax) && price <= budgetMax * 1.1) {
        budgetMatchScore = 60;
        missingCriteria.push("Budget dépassé");
      } else if (Number.isFinite(budgetMax)) {
        budgetMatchScore = 25;
        missingCriteria.push("Budget dépassé");
      } else budgetMatchScore = 70;
      if (Number.isFinite(budgetMin) && price < budgetMin) {
        budgetMatchScore = Math.max(20, (budgetMatchScore || 70) - 20);
      }
    }
    const itemCity = normalizeText(item.city || item.location || "");
    const locationMatchScore = targetCity ? (itemCity.includes(targetCity) ? 100 : 25) : null;
    if (targetCity && locationMatchScore < 100) missingCriteria.push("Ville différente");
    const details = normalizeText(item.details || "");
    if (targetType && details && !details.includes(targetType)) missingCriteria.push("Type différent");
    const filterTotal = requiredFilters.length + requiredRules.length;
    let filterMatchScore = filterTotal ? Math.round((matchedFilters.length / filterTotal) * 100) : null;
    if (excludedPresent.length) {
      filterMatchScore = Math.max(0, Number(filterMatchScore || 70) - excludedPresent.length * 30);
      missingCriteria.push(`Filtres exclus présents: ${excludedPresent.join(", ")}`);
    }
    const availabilityMatchScore =
      criteria.availability === "now" ? (item.availableNow === true ? 100 : 40) : null;
    const rating = Number(item.averageRating || item.rating || 0);
    const ratingMatchScore = Number.isFinite(rating) && rating > 0 ? Math.min(100, Math.round((rating / 5) * 100)) : null;
    const globalScore = computeWeightedGlobalScore({
      filterMatchScore,
      budgetMatchScore,
      locationMatchScore,
      availabilityMatchScore,
      ratingMatchScore,
    });
    const matchedCriteria = [];
    if (matchedFilters.length) matchedCriteria.push(`Filtres: ${matchedFilters.join(", ")}`);
    if (budgetMatchScore !== null && budgetMatchScore >= 60) matchedCriteria.push("Budget OK");
    if (locationMatchScore !== null && locationMatchScore >= 80) matchedCriteria.push("Localisation OK");
    const exactMatch =
      (filterMatchScore === null || filterMatchScore >= 95) &&
      (budgetMatchScore === null || budgetMatchScore >= 95) &&
      (locationMatchScore === null || locationMatchScore >= 95) &&
      missingCriteria.length === 0;
    const shortReason = matchedCriteria.length
      ? matchedCriteria.slice(0, 2).join(" | ")
      : "Correspondance partielle";
    return {
      ...item,
      filterMatchScore: filterMatchScore ?? 0,
      budgetMatchScore: budgetMatchScore ?? 0,
      locationMatchScore: locationMatchScore ?? 0,
      globalScore,
      matchedFilters,
      missingFilters,
      matchedCriteria,
      missingCriteria,
      shortReason,
      exactMatch,
    };
  });
  return ranked.sort((a, b) => {
    if (a.exactMatch !== b.exactMatch) return a.exactMatch ? -1 : 1;
    if (b.globalScore !== a.globalScore) return b.globalScore - a.globalScore;
    if (b.filterMatchScore !== a.filterMatchScore) return b.filterMatchScore - a.filterMatchScore;
    const aPrice = Number(a.price || 0);
    const bPrice = Number(b.price || 0);
    if (Number.isFinite(criteria.budgetMax)) {
      const da = Math.abs(aPrice - Number(criteria.budgetMax));
      const db = Math.abs(bPrice - Number(criteria.budgetMax));
      if (da !== db) return da - db;
    }
    const ar = Number(a.averageRating || a.rating || 0);
    const br = Number(b.averageRating || b.rating || 0);
    if (br !== ar) return br - ar;
    if (a.availableNow !== b.availableNow) return a.availableNow ? -1 : 1;
    return 0;
  });
};

const toPublicDirectoryProfile = (user, reviewStatsByUserId = new Map()) => {
  const userId = Number(user?.id || 0);
  if (!userId) return null;
  const role = String(user?.user_role || "").toLowerCase();
  const owner = user?.owner || null;
  const student = user?.etudiant || null;
  const stats = reviewStatsByUserId.get(userId) || { averageRating: null, reviewsCount: 0 };

  const studentFullName = `${student?.prenom || ""} ${student?.nom || ""}`.trim();
  const displayName =
    studentFullName ||
    owner?.agencyName ||
    user?.username ||
    user?.email ||
    `user-${userId}`;

  const city =
    student?.preferredLocation ||
    student?.address ||
    owner?.address ||
    null;

  return {
    userId,
    name: displayName,
    role: role || (owner ? "owner" : "student"),
    city,
    averageRating: stats.averageRating,
    reviewsCount: stats.reviewsCount,
    verified: owner?.verified === true || false,
    email: user?.email || null,
    phone: owner?.phone || student?.phone || null,
  };
};

const buildUserReviewStatsMap = async (userIds = []) => {
  const normalizedIds = userIds
    .map((id) => Number(id))
    .filter((id) => Number.isFinite(id) && id > 0);
  if (!normalizedIds.length) return new Map();

  const reviews = await strapi.db.query("api::review.review").findMany({
    where: {
      reviewType: "user",
      reviewedUser: { id: { $in: normalizedIds } },
    },
    populate: ["reviewedUser"],
  });

  const buckets = new Map();
  for (const review of reviews) {
    const reviewedUserId = Number(review?.reviewedUser?.id || review?.reviewedUser || 0);
    if (!reviewedUserId) continue;
    const current = buckets.get(reviewedUserId) || { sum: 0, count: 0 };
    current.sum += Number(review?.rating || 0);
    current.count += 1;
    buckets.set(reviewedUserId, current);
  }

  const stats = new Map();
  for (const id of normalizedIds) {
    const bucket = buckets.get(id);
    if (!bucket || bucket.count <= 0) {
      stats.set(id, { averageRating: null, reviewsCount: 0 });
      continue;
    }
    stats.set(id, {
      averageRating: Number((bucket.sum / bucket.count).toFixed(2)),
      reviewsCount: bucket.count,
    });
  }
  return stats;
};

const analyzeAssistantMessage = (rawMessage = "", context = {}) => {
  const source = String(rawMessage || "").trim();
  // STEP 1: detect explicit override from raw message
  const detectedOverride = detectLanguageOverride(source);
  // STEP 2: remove override instructions before any further processing
  const cleanedMessage = removeLanguageOverride(source);
  const responseStyle = detectResponseStyle(source, context.languageOverride || null);

  // STEP 3: hard out-of-scope before city/filter extraction
  if (isHardOutOfScopeRequest(cleanedMessage)) {
    return {
      responseStyle,
      cleanedMessage,
      scope: "outOfScope",
      intent: "outOfScope",
      target: null,
      filters: [],
      city: null,
      budget: null,
      shouldSearch: false,
      expandLocation: false,
      isFollowUp: false,
      detectedOverride,
    };
  }

  const hasLastLogements = Array.isArray(context.lastLogementResults) && context.lastLogementResults.length > 0;
  const hasLastRoommates = Array.isArray(context.lastRoommateResults) && context.lastRoommateResults.length > 0;

  // STEP 4: follow-up advice
  if (isDecisionAdviceRequest(cleanedMessage)) {
    return {
      responseStyle,
      cleanedMessage,
      scope: "inScope",
      intent: "decisionAdvice",
      target: hasLastLogements ? "logement" : hasLastRoommates ? "roommate" : null,
      filters: [],
      city: null,
      budget: null,
      shouldSearch: false,
      expandLocation: false,
      isFollowUp: true,
      detectedOverride,
    };
  }

  // STEP 5: message writing
  if (isMessageWritingRequest(cleanedMessage) || isContactDraftRequest(cleanedMessage)) {
    return {
      responseStyle,
      cleanedMessage,
      scope: "inScope",
      intent: "messageWriting",
      target: parseMessageTarget(cleanedMessage, context),
      filters: [],
      city: null,
      budget: null,
      shouldSearch: false,
      expandLocation: false,
      isFollowUp: true,
      detectedOverride,
    };
  }

  // STEP 6: search routing
  const advanced = extractAdvancedCriteria(cleanedMessage, responseStyle);
  const hasHousingIntent =
    HOUSING_INTENT_REGEX.test(normalizeText(cleanedMessage)) ||
    hasRentalIntentFromText(normalizeText(cleanedMessage)) ||
    hasHousingDomainIntent(cleanedMessage);
  const hasRoommateIntent =
    /\b(binome|binome|coloc|colocation|colocataire|roommate)\b/.test(normalizeText(cleanedMessage)) ||
    /(شريك سكن|كولكاسيون|كوليكاسيون)/.test(cleanedMessage);
  const city = advanced.city || null;
  const budget = advanced.budgetMax ?? advanced.budgetMin ?? null;
  const filters = Array.isArray(advanced.filters) ? advanced.filters : [];
  const hasOnlyCity = Boolean(city && !hasHousingIntent && !hasRoommateIntent && !budget && !filters.length);
  const hasOnlyFilters = Boolean(filters.length && !hasHousingIntent && !city && !budget);
  const hasOnlyBudget = Boolean(budget && !hasHousingIntent && !city && !filters.length);

  if (hasOnlyCity || hasOnlyFilters || hasOnlyBudget || advanced.intent === "vague") {
    return {
      responseStyle,
      cleanedMessage,
      scope: "inScope",
      intent: "vague",
      target: null,
      filters,
      city,
      budget,
      shouldSearch: false,
      expandLocation: false,
      isFollowUp: false,
      detectedOverride,
    };
  }

  if (hasHousingIntent || advanced.intent === "logement") {
    return {
      responseStyle,
      cleanedMessage,
      scope: "inScope",
      intent: "logement",
      target: "logement",
      filters,
      city,
      budget,
      shouldSearch: true,
      expandLocation: false,
      isFollowUp: false,
      detectedOverride,
    };
  }
  if (hasRoommateIntent || advanced.intent === "roommate") {
    return {
      responseStyle,
      cleanedMessage,
      scope: "inScope",
      intent: "roommate",
      target: "roommate",
      filters,
      city,
      budget,
      shouldSearch: false,
      expandLocation: false,
      isFollowUp: false,
      detectedOverride,
    };
  }

  return {
    responseStyle,
    cleanedMessage,
    scope: "inScope",
    intent: "vague",
    target: null,
    filters,
    city,
    budget,
    shouldSearch: false,
    expandLocation: false,
    isFollowUp: false,
    detectedOverride,
  };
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

  const parsedAmenities = parseAmenitiesFromMessage(message);
  const payloadAmenities = payloadEntities.amenities || data.amenities;
  const mergedAmenities =
    payloadAmenities && typeof payloadAmenities === "object"
      ? { ...parsedAmenities, ...payloadAmenities }
      : parsedAmenities;

  return {
    city: payloadEntities.city || data.city || smartCityFromText(message),
    maxPrice:
      payloadEntities.maxPrice ||
      data.maxPrice ||
      parseBudgetFromMessage(message) ||
      null,
    type: payloadEntities.type || data.type || smartTypeFromText(message),
    peopleCount: payloadEntities.peopleCount || data.peopleCount || parsePeopleCountFromMessage(message),
    amenities: mergedAmenities,
    sortBy: payloadEntities.sortBy || data.sortBy || parseSortFromMessage(message),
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
    { publicationPaymentStatus: "paid" },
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
          publicationPaymentStatus: "paid",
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
          publicationPaymentStatus: "paid",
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
          publicationPaymentStatus: "paid",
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

      const reservationService = strapi.service("api::reservation.reservation");
      const reservation = await reservationService.create(userId, {
        type: "booking",
        logementId: Number(logement.id),
        startDate: safeEntities.startDate || safeEntities.date || null,
        endDate: safeEntities.endDate || safeEntities.date || null,
        numberOfMonths: safeEntities.stayDurationMonths || null,
        message: `Réservation créée via agent IA (${message || "chat"})`,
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
          publicationPaymentStatus: "paid",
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
  async resyncFirestore(options = {}) {
    return await resyncAgentIAMessagesToFirestore(options);
  },

  async logMessages(user, data = {}) {
    const result = await persistClientAgentMessages(user, data);
    return {
      message: "Historique agent IA sauvegardé",
      data: result,
    };
  },

  async profileDirectory(query = {}) {
    const role = String(query.role || "").trim().toLowerCase();
    const q = String(query.q || query.query || "").trim();
    const limitRaw = Number(query.limit ?? 100);
    const limit = Number.isFinite(limitRaw) ? Math.min(Math.max(limitRaw, 1), 500) : 100;
    const pageRaw = Number(query.page ?? 1);
    const page = Number.isFinite(pageRaw) ? Math.max(pageRaw, 1) : 1;
    const start = (page - 1) * limit;

    const andFilters = [];
    if (role === "owner" || role === "student") {
      andFilters.push({ user_role: role });
    }
    if (q) {
      andFilters.push({
        $or: [
          { username: { $containsi: q } },
          { email: { $containsi: q } },
          { owner: { agencyName: { $containsi: q } } },
          { etudiant: { prenom: { $containsi: q } } },
          { etudiant: { nom: { $containsi: q } } },
        ],
      });
    }

    const where = andFilters.length ? { $and: andFilters } : {};
    const users = await strapi.db.query("plugin::users-permissions.user").findMany({
      where,
      populate: ["owner", "etudiant"],
      limit,
      offset: start,
      orderBy: [{ createdAt: "desc" }],
    });

    const userIds = users.map((u) => Number(u.id)).filter((id) => Number.isFinite(id) && id > 0);
    const reviewStatsByUserId = await buildUserReviewStatsMap(userIds);
    const profiles = users
      .map((user) => toPublicDirectoryProfile(user, reviewStatsByUserId))
      .filter(Boolean);

    return {
      message: "Profils publics récupérés",
      data: {
        profiles,
        page,
        limit,
        count: profiles.length,
      },
    };
  },

  async chat(user, data = {}) {
    const request = (data.message || data.question || "").trim();
    if (!request) throw new Error("Message utilisateur requis");
    const state = getConversationState(user.id);
    const messageAnalysis = analyzeAssistantMessage(request, state || {});
    const cleanedRequest = messageAnalysis.cleanedMessage;
    const responseStyle = messageAnalysis.responseStyle;
    const finalizeChat = async (result) => {
      if (data.clientHistorySync !== true) {
        await persistAgentIAExchange({
          user,
          data,
          request,
          cleanedRequest,
          responseStyle,
          result,
        });
      }
      return result;
    };
    if (messageAnalysis.detectedOverride) {
      setConversationState(user.id, { languageOverride: responseStyle });
    }
    const lastQuestionType = state?.lastQuestionType || null;
    if (isGreetingRequest(cleanedRequest)) {
      const reply = getResponseText(responseStyle, "greeting");
      return await finalizeChat({
        reply,
        logements: [],
        matches: [],
        intent: "GREETING",
        effectiveIntent: "GREETING",
        aiUsed: false,
        message: "Greeting SmartStay",
        data: {
          answer: reply,
          intent: "GREETING",
          aiUsed: false,
          context: { logements: [], matches: [] },
        },
      });
    }
    if (messageAnalysis.intent === "outOfScope" || isHardOutOfScopeRequest(cleanedRequest)) {
      const reply = isWeatherRequest(cleanedRequest)
        ? getResponseText(responseStyle, "weatherOutOfScope")
        : getResponseText(responseStyle, "outOfScope");
      return await finalizeChat({
        reply,
        logements: [],
        matches: [],
        intent: "OUT_OF_SCOPE",
        effectiveIntent: "OUT_OF_SCOPE",
        aiUsed: false,
        message: "Garde-fou hors domaine SmartStay",
        data: {
          answer: reply,
          intent: "OUT_OF_SCOPE",
          aiUsed: false,
          context: { logements: [], matches: [] },
        },
      });
    }
    if (isOutOfCountryLocationRequest(cleanedRequest)) {
      const outOfCountryReply = getResponseText(responseStyle, "outOfCountry");
      return await finalizeChat({
        reply: outOfCountryReply,
        logements: [],
        matches: [],
        intent: "OUT_OF_COUNTRY_LOCATION",
        effectiveIntent: "OUT_OF_COUNTRY_LOCATION",
        aiUsed: false,
        message: "Garde-fou localisation hors Tunisie",
        data: {
          answer: outOfCountryReply,
          intent: "OUT_OF_COUNTRY_LOCATION",
          aiUsed: false,
          context: { logements: [], matches: [] },
        },
      });
    }
    if (isUnsupportedHousingRequest(cleanedRequest)) {
      const reply = getResponseText(responseStyle, "unsupportedHousing");
      return await finalizeChat({
        reply,
        logements: [],
        matches: [],
        intent: "UNSUPPORTED_HOUSING",
        effectiveIntent: "UNSUPPORTED_HOUSING",
        aiUsed: false,
        message: "Unsupported housing purchase/sell request",
        data: {
          answer: reply,
          intent: "UNSUPPORTED_HOUSING",
          aiUsed: false,
          context: { logements: [], matches: [] },
        },
      });
    }
    if (messageAnalysis.intent === "vague" || isUnknownRequest(cleanedRequest, lastQuestionType)) {
      const reply = getResponseText(responseStyle, "vagueClarification");
      return await finalizeChat({
        reply,
        logements: [],
        matches: [],
        intent: "UNKNOWN",
        effectiveIntent: "UNKNOWN",
        aiUsed: false,
        message: "Message ambigu sans signal SmartStay",
        data: {
          answer: reply,
          intent: "UNKNOWN",
          aiUsed: false,
          context: { logements: [], matches: [] },
        },
      });
    }
    const baseIntent = detectRouterIntent(cleanedRequest);
    const intent = resolveIntentWithContext(
      cleanedRequest,
      baseIntent,
      lastQuestionType
    );
    const mappedIntent =
      messageAnalysis.intent === "decisionAdvice"
        ? "DECISION_ADVICE"
        : messageAnalysis.intent === "messageWriting"
        ? "MESSAGE_WRITING"
        : messageAnalysis.intent === "logement"
        ? "SEARCH_LOGEMENT"
        : messageAnalysis.intent === "roommate"
        ? "MATCH_COLOCATION"
        : intent;
    logAssistant("info", {
      routeDebug: true,
      rawMessage: request,
      normalizedMessage: normalizeText(request),
      detectedOverride: messageAnalysis.detectedOverride || null,
      cleanedMessage: cleanedRequest,
      responseStyle,
      detectedIntent: mappedIntent,
      city: messageAnalysis.city || null,
      filters: Array.isArray(messageAnalysis.filters) ? messageAnalysis.filters : [],
      shouldSearch: messageAnalysis.shouldSearch === true,
      expandLocation: messageAnalysis.expandLocation === true,
    });
    console.log("rawMessage:", request);
    console.log("normalizedMessage:", normalizeText(request));
    console.log("responseStyle:", responseStyle);
    console.log("cleanedMessage:", cleanedRequest);
    const hasRememberedMatches = Array.isArray(state?.lastMatches) && state.lastMatches.length > 0;
    const effectiveIntent = isShortWhyRequest(cleanedRequest) && hasRememberedMatches
      ? "AFTER_MATCH_EXPLAIN"
      : mappedIntent;
    const profile = await getStudentProfile(user.id).catch(() => null);

    let logements = [];
    let matches = [];
    let forceReply = null;

  if (effectiveIntent === "GENERAL_CONFIRMATION") {
    forceReply =
        "Top 🙌 juste pour confirmer: tu veux des logements ou un matching colocation ?";
      setConversationState(user.id, { lastQuestionType: "CHOICE_LOGEMENT_OR_COLOC" });
    }

  if (effectiveIntent === "GENERAL_REJECTION") {
    forceReply =
        "Pas de souci 👌 تحب نعاونك في logement ولا coloc ?";
      setConversationState(user.id, { lastQuestionType: "CHOICE_LOGEMENT_OR_COLOC" });
    }

  if (effectiveIntent === "GENERAL_UNCLEAR") {
      forceReply = "تحب نعاونك في logement ولا coloc ?";
      setConversationState(user.id, { lastQuestionType: "CHOICE_LOGEMENT_OR_COLOC" });
    }

    if (effectiveIntent === "GENERAL") {
      const lower = normalizeText(cleanedRequest);
      const mentionsLogement = /\b(logement|studio|chambre)\b/.test(lower);
      const mentionsColoc = /\b(coloc|compatible|colocation)\b/.test(lower);
      if (mentionsLogement && mentionsColoc) {
        forceReply =
          "Je peux t’aider sur les deux 👌 tu veux d’abord des logements ou un matching colocation ?";
      } else {
        forceReply =
          "Je peux t’aider pour logement ou colocation. T7eb nlawjoulk logement wela coloc compatible ?";
      }
      setConversationState(user.id, { lastQuestionType: "CHOICE_LOGEMENT_OR_COLOC" });
    }

    if (effectiveIntent === "AFTER_MATCH_FOUND_SHOW") {
      const rememberedMatches = Array.isArray(state?.lastMatches)
        ? state.lastMatches.map(normalizeMatchForChat)
        : [];
      matches = rememberedMatches;
      forceReply =
        rememberedMatches.length > 0
          ? "Bien sûr 👌 voici encore les profils compatibles."
          : "Je n’ai plus les anciens résultats en mémoire. N3awed n3aml matching ?";
      setConversationState(user.id, { lastQuestionType: "AFTER_MATCH_FOUND" });
    }

    if (effectiveIntent === "AFTER_MATCH_FOUND_REJECT") {
      const rememberedMatches = Array.isArray(state?.lastMatches)
        ? state.lastMatches.map(normalizeMatchForChat)
        : [];
      matches = rememberedMatches;
      forceReply =
        "Parfait, on ajuste ensemble 👌 tu veux modifier quoi: budget, ville ou lifestyle ?";
      setConversationState(user.id, { lastQuestionType: "AFTER_MATCH_FOUND" });
    }

    if (effectiveIntent === "AFTER_MATCH_EXPLAIN") {
      const rememberedMatches = Array.isArray(state?.lastMatches)
        ? state.lastMatches.map(normalizeMatchForChat)
        : [];
      matches = rememberedMatches;
      forceReply = rememberedMatches.length
        ? buildMatchDecisionReply(rememberedMatches[0])
        : "Lazem naamlou recherche colocation d’abord. Ekteb: coloc.";
      setConversationState(user.id, { lastQuestionType: "AFTER_MATCH_FOUND" });
    }

    if (effectiveIntent === "AFTER_MATCH_DRAFT_MESSAGE") {
      const rememberedMatches = Array.isArray(state?.lastMatches)
        ? state.lastMatches.map(normalizeMatchForChat)
        : [];
      const draftTone = detectContactDraftTone(cleanedRequest);
      matches = rememberedMatches;
      forceReply = rememberedMatches.length
        ? buildColocContactDraft(rememberedMatches[0], draftTone)
        : "Lazem naamlou recherche colocation d’abord. Ekteb: coloc.";
      setConversationState(user.id, { lastQuestionType: "AFTER_MATCH_FOUND" });
    }

    if (effectiveIntent === "DECISION_ADVICE") {
      const lastLogementResults = Array.isArray(state?.lastLogementResults)
        ? state.lastLogementResults
        : [];
      const lastRoommateResults = Array.isArray(state?.lastRoommateResults)
        ? state.lastRoommateResults
        : [];
      forceReply = buildDecisionAdviceReply({
        responseStyle,
        logements: lastLogementResults,
        roommates: lastRoommateResults,
      });
      setConversationState(user.id, { lastQuestionType: "AFTER_DECISION_ADVICE" });
    }

    if (effectiveIntent === "MESSAGE_WRITING") {
      forceReply = buildMessageWritingReply({
        responseStyle,
        message: cleanedRequest,
        state,
      });
      setConversationState(user.id, { lastQuestionType: "AFTER_MESSAGE_WRITING" });
    }

    if (effectiveIntent === "AFTER_PROFILE_ANALYSIS") {
      const analysisPayload = buildProfileAnalysisPayload(profile);
      forceReply = isProfileAnalysisComplete(analysisPayload)
        ? await buildProfileAnalysisReplyWithAi(analysisPayload, responseStyle)
        : buildMissingProfileFieldsReply(analysisPayload);
      setConversationState(user.id, { lastQuestionType: "AFTER_PROFILE_ANALYSIS" });
    }

    if (effectiveIntent === "SEARCH_LOGEMENT") {
      clearConversationState(user.id);
      const logementService = strapi.service("api::logement.logement");
      if (!logementService || typeof logementService.find !== "function") {
        throw new Error("Service logement indisponible");
      }

      const advancedCriteria = extractAdvancedCriteria(cleanedRequest, responseStyle);
      const normalizedRequest = normalizeText(cleanedRequest);
      const entities = parseEntitiesFromChat(cleanedRequest, data);
      const locationExtraction = extractLocationFromMessage(cleanedRequest);
      const city =
        advancedCriteria.city || entities.city || locationExtraction.value || smartCityFromText(cleanedRequest);
      const budget = advancedCriteria.budgetMax ?? entities.maxPrice ?? parseBudgetFromMessage(cleanedRequest);
      const budgetMin = advancedCriteria.budgetMin ?? null;
      const type = advancedCriteria.logementType || entities.type || parseHousingTypeFromMessage(cleanedRequest);
      const hasRentalIntent = hasRentalIntentKeyword(cleanedRequest);
      if (hasRentalIntent) {
        console.log("RENTAL INTENT DETECTED:", cleanedRequest);
      }
      const amenities = entities.amenities || parseAmenitiesFromMessage(cleanedRequest);
      if (Array.isArray(advancedCriteria.filters) && advancedCriteria.filters.length) {
        amenities.amenities = [...new Set([...(amenities.amenities || []), ...advancedCriteria.filters])];
      }
      if (Array.isArray(advancedCriteria.houseRules) && advancedCriteria.houseRules.length) {
        amenities.houseRules = [...new Set([...(amenities.houseRules || []), ...advancedCriteria.houseRules])];
      }
      amenities.excludedFilters = advancedCriteria.excludedFilters || amenities.excludedFilters || [];
      amenities.negativeFilters = advancedCriteria.negativeFilters || amenities.negativeFilters || [];
      const sortBy = entities.sortBy || parseSortFromMessage(cleanedRequest);
      const detectedFilterLabels = summarizeDetectedFilters(amenities);
      const hasAmenitySignal = detectedFilterLabels.length > 0;
      const hasHousingIntent =
        HOUSING_INTENT_REGEX.test(normalizedRequest) ||
        hasRentalIntent ||
        hasHousingDomainIntent(cleanedRequest);
      const filterIntro = detectedFilterLabels.length
        ? getResponseText(responseStyle, "filterIntro", {
            filters: detectedFilterLabels.join(", "),
          })
        : null;
      if (amenities?.wantsPetsAllowed) {
        forceReply =
          "Actuellement, je peux filtrer seulement les logements sans animaux.";
      }
      const hasVagueHousingKeyword = /\b(dar|sokna|logement|maison|bit|bita)\b/.test(normalizedRequest);
      const hasSpecificHousingTypeKeyword = /\b(studio|appartement|appart|chambre)\b/.test(
        normalizedRequest
      );
      const isGenericHousingWordOnly = hasVagueHousingKeyword && !hasSpecificHousingTypeKeyword;
      const looksLikeVagueHousing =
        (/\b(nheb|n7eb|je veux|cherche)\b/.test(normalizedRequest) ||
          hasRentalIntentFromText(cleanedRequest)) &&
        (hasVagueHousingKeyword || hasRentalIntentFromText(cleanedRequest)) &&
        !city &&
        budget === null &&
        !hasAmenitySignal &&
        (!type || isGenericHousingWordOnly);

      const isRentalWordOnlyClarification =
        hasRentalIntent &&
        !city &&
        budget === null &&
        budgetMin === null &&
        !hasSpecificHousingTypeKeyword &&
        !hasAmenitySignal;

      const isVagueLogementClarification =
        !hasRentalIntent &&
        !city &&
        budget === null &&
        budgetMin === null &&
        hasVagueHousingKeyword &&
        !hasSpecificHousingTypeKeyword &&
        !hasAmenitySignal;

      const isAmenityOnlyRequest =
        hasAmenitySignal &&
        !hasHousingIntent &&
        !city &&
        budget === null &&
        budgetMin === null &&
        !type;

      const isBudgetOnlyRequest =
        (budget !== null || budgetMin !== null) && !city && !hasHousingIntent && !type;

      if (isRentalWordOnlyClarification) {
        forceReply = getResponseText(responseStyle, "rentalClarification");
      }

      if (isVagueLogementClarification) {
        forceReply = getResponseText(responseStyle, "vagueClarification");
      }

      if (looksLikeVagueHousing) {
        forceReply = hasRentalIntent
          ? getResponseText(responseStyle, "rentalClarification")
          : getResponseText(responseStyle, "vagueClarification");
      }

      if (hasRentalIntent && !city && budget !== null) {
        forceReply = getResponseText(responseStyle, "rentalCityOnly");
      }

      if (isAmenityOnlyRequest || isBudgetOnlyRequest || advancedCriteria.intent === "vague") {
        forceReply =
          responseStyle === RESPONSE_STYLES.FRENCH
            ? "Pour bien chercher, précise la ville et ton budget. Tu peux aussi ajouter des filtres comme WIFI, Parking ou Climatisation."
            : responseStyle === RESPONSE_STYLES.TN_ARABIC
            ? "باش نلوجلك مليح، قولي في أي ville وشنوة budget متاعك؟ وتنجم تزيد filtres كيما WIFI، Parking ولا Climatisation."
            : "Bech nlawjlek mli7, 9olli fi ay ville w chnowa budget mte3ek? T7eb WIFI, Parking wala Climatisation?";
      }

      if (amenities?.wantsPetsAllowed) {
        forceReply =
          "Actuellement, je peux filtrer seulement les logements sans animaux.";
      }

      const hasCoreSignal = Boolean(
        city ||
          budget !== null ||
          budgetMin !== null ||
          type ||
          hasAmenitySignal ||
          hasHousingDomainIntent(cleanedRequest) ||
          /\b(logement|studio|appartement|chambre|bit|bita|dar|sokna|maison)\b/.test(
            normalizeText(cleanedRequest)
          ) ||
          hasRentalIntentFromText(cleanedRequest)
      );
      if (!hasCoreSignal && !forceReply) {
        forceReply = getResponseText(responseStyle, "vagueClarification");
      } else {
        if (!forceReply) {
        const searchParams = {
          page: 1,
          pageSize: 10,
          ...(budget !== null ? { maxPrice: Number(budget) } : {}),
          ...(budgetMin !== null ? { minPrice: Number(budgetMin) } : {}),
          ...(type ? { details: type } : {}),
          ...(city ? { location: city } : {}),
          ...(amenities?.wifi ? { wifi: "true" } : {}),
          ...(amenities?.furnished ? { furnished: "true" } : {}),
          ...(amenities?.nearUniversity ? { nearUniversity: "true" } : {}),
          ...(amenities?.transport ? { transport: "true" } : {}),
          ...(amenities?.calme ? { calme: "true" } : {}),
          ...(entities.peopleCount ? { peopleCount: Number(entities.peopleCount) } : {}),
          ...(Array.isArray(amenities?.amenities) && amenities.amenities.length
            ? { amenities: amenities.amenities.join(",") }
            : {}),
          ...(Array.isArray(amenities?.houseRules) && amenities.houseRules.length
            ? { houseRules: amenities.houseRules.join(",") }
            : {}),
          ...(sortBy ? { sortBy } : {}),
        };

        const result = await logementService.find(searchParams);
        logements = Array.isArray(result?.data) ? result.data : [];
        const ranked = scoreAndRankLogements(logements, {
          ...advancedCriteria,
          city,
          budgetMax: budget,
          budgetMin,
          logementType: type,
          filters: amenities.amenities || [],
          houseRules: amenities.houseRules || [],
          excludedFilters: amenities.excludedFilters || [],
          availability: advancedCriteria.availability,
        });
        logements = ranked;
        if (!logements.length) {
          const noResultReply = city
            ? getResponseText(responseStyle, "noCityNow", { city })
            : getResponseText(responseStyle, "noResult");
          forceReply = filterIntro ? `${filterIntro}\n${noResultReply}` : noResultReply;
        } else {
          const top = logements[0];
          const topScore = Number(top?.globalScore || top?.filterMatchScore || top?.relevanceScore || 0);
          const baseReply =
            top && topScore > 0
              ? `${getResponseText(responseStyle, "foundWithCount", {
                  count: logements.length,
                })} ${top.title || "Logement"} (${topScore}%).`
              : getResponseText(responseStyle, "foundWithCount", {
                  count: logements.length,
                });
          if (!top.exactMatch) {
            const relaxHint = top.missingFilters?.[0] || top.missingCriteria?.[0] || "budget";
            const fallbackHint =
              responseStyle === RESPONSE_STYLES.FRENCH
                ? `Je n’ai pas trouvé de logement qui correspond à 100% à tes critères 😕\nJe te montre les résultats les plus proches. On peut aussi assouplir le filtre ${relaxHint} ou augmenter légèrement le budget.`
                : responseStyle === RESPONSE_STYLES.TN_ARABIC
                ? `ما لقيتش logement يطابق 100% الشروط 😕\nنورّيك أقرب النتائج، ونجموا نخففوا filtre ${relaxHint} ولا نزيدوا شوية في budget.`
                : `Ma l9itech logement ymatchi 100% chroutek 😕\nNwarik a9reb résultats, w najmou nkhafou filtre: ${relaxHint} wala nzidou chwaya fel budget.`;
            forceReply = filterIntro ? `${filterIntro}\n${fallbackHint}` : fallbackHint;
          } else {
            forceReply = filterIntro ? `${filterIntro}\n${baseReply}` : baseReply;
          }
        }
        setConversationState(user.id, {
          lastLogementResults: logements.slice(0, 5),
          lastIntent: "SEARCH_LOGEMENT",
          lastSelectedProfile: logements[0]
            ? { target: "owner", logementId: Number(logements[0].id || 0) || null }
            : null,
        });
        }
      }
    }

    if (effectiveIntent === "SEARCH_LOGEMENT_SMART") {
      clearConversationState(user.id);
      const logementService = strapi.service("api::logement.logement");
      if (!logementService || typeof logementService.find !== "function") {
        throw new Error("Service logement indisponible");
      }

      const advancedCriteria = extractAdvancedCriteria(cleanedRequest, responseStyle);
      const entities = parseEntitiesFromChat(cleanedRequest, data);
      const locationExtraction = extractLocationFromMessage(cleanedRequest);
      const city = advancedCriteria.city || entities.city || locationExtraction.value || smartCityFromText(cleanedRequest);
      const budget = advancedCriteria.budgetMax ?? entities.maxPrice ?? parseBudgetFromMessage(cleanedRequest);
      const budgetMin = advancedCriteria.budgetMin ?? null;
      const details = advancedCriteria.logementType || entities.type || parseHousingTypeFromMessage(cleanedRequest);
      const peopleCount = entities.peopleCount ?? parsePeopleCountFromMessage(cleanedRequest);
      const amenities = entities.amenities || parseAmenitiesFromMessage(cleanedRequest);
      if (Array.isArray(advancedCriteria.filters) && advancedCriteria.filters.length) {
        amenities.amenities = [...new Set([...(amenities.amenities || []), ...advancedCriteria.filters])];
      }
      if (Array.isArray(advancedCriteria.houseRules) && advancedCriteria.houseRules.length) {
        amenities.houseRules = [...new Set([...(amenities.houseRules || []), ...advancedCriteria.houseRules])];
      }
      amenities.excludedFilters = advancedCriteria.excludedFilters || amenities.excludedFilters || [];
      const sortBy = entities.sortBy || parseSortFromMessage(cleanedRequest);
      const detectedFilterLabels = summarizeDetectedFilters(amenities);
      const hasAmenitySignal = detectedFilterLabels.length > 0;
      const filterIntro = detectedFilterLabels.length
        ? getResponseText(responseStyle, "filterIntro", {
            filters: detectedFilterLabels.join(", "),
          })
        : null;
      const hasCoreSignal = Boolean(
        city ||
          budget !== null ||
          budgetMin !== null ||
          details ||
          peopleCount ||
          hasAmenitySignal ||
          hasHousingDomainIntent(cleanedRequest) ||
          /\b(logement|studio|appartement|chambre)\b/.test(normalizeText(cleanedRequest))
      );
      if (!hasCoreSignal) {
        forceReply = getResponseText(responseStyle, "vagueClarification");
      }

      const searchParams = hasCoreSignal
        ? {
            page: 1,
            pageSize: 10,
            ...(budget !== null ? { maxPrice: Number(budget) } : {}),
            ...(budgetMin !== null ? { minPrice: Number(budgetMin) } : {}),
            ...(details ? { details } : {}),
            ...(city ? { location: city } : {}),
            ...(amenities?.wifi ? { wifi: "true" } : {}),
            ...(amenities?.furnished ? { furnished: "true" } : {}),
            ...(amenities?.nearUniversity ? { nearUniversity: "true" } : {}),
            ...(amenities?.transport ? { transport: "true" } : {}),
            ...(amenities?.calme ? { calme: "true" } : {}),
            ...(peopleCount ? { peopleCount: Number(peopleCount) } : {}),
            ...(Array.isArray(amenities?.amenities) && amenities.amenities.length
              ? { amenities: amenities.amenities.join(",") }
              : {}),
            ...(Array.isArray(amenities?.houseRules) && amenities.houseRules.length
              ? { houseRules: amenities.houseRules.join(",") }
              : {}),
            ...(sortBy ? { sortBy } : {}),
          }
        : null;

      if (searchParams) {
        const result = await logementService.find(searchParams);
        logements = Array.isArray(result?.data) ? result.data : [];
        logements = scoreAndRankLogements(logements, {
          ...advancedCriteria,
          city,
          budgetMax: budget,
          budgetMin,
          logementType: details,
          filters: amenities.amenities || [],
          houseRules: amenities.houseRules || [],
          excludedFilters: amenities.excludedFilters || [],
        });
      }
      if (hasCoreSignal && !logements.length) {
        const noResultReply = city
          ? getResponseText(responseStyle, "noCityNow", { city })
          : getResponseText(responseStyle, "noResult");
        forceReply = filterIntro ? `${filterIntro}\n${noResultReply}` : noResultReply;
      } else if (hasCoreSignal && logements.length > 0) {
        const top = logements[0];
        const topScore = Number(top?.relevanceScore || 0);
        const baseReply =
          top && topScore > 0
            ? `${getResponseText(responseStyle, "foundWithCount", {
                count: logements.length,
              })} ${top.title || "Logement"} (${topScore}%).`
            : getResponseText(responseStyle, "foundWithCount", {
                count: logements.length,
              });
        forceReply = filterIntro ? `${filterIntro}\n${baseReply}` : baseReply;
      }
      setConversationState(user.id, {
        lastLogementResults: logements.slice(0, 5),
        lastIntent: "SEARCH_LOGEMENT_SMART",
        lastSelectedProfile: logements[0]
          ? { target: "owner", logementId: Number(logements[0].id || 0) || null }
          : null,
      });
    }

    if (effectiveIntent === "MATCH_COLOCATION") {
      clearConversationState(user.id);
      if (!hasMinimumColocationPreferences(profile)) {
        forceReply =
          "Pour faire un matching précis, j’ai besoin au moins de ta ville et ton budget. Tu peux les compléter ?";
      }
      const colocationService = require("../../colocation/services/colocation");
      const matchResult = await colocationService.matchColocation(Number(user.id), {
        responseStyle,
        userMessage: cleanedRequest,
      });
      matches = Array.isArray(matchResult?.matches)
        ? matchResult.matches.map(normalizeMatchForChat)
        : [];
      const preferenceSnapshot = normalizePreferences(profile || {});
      const fallbackCity = smartCityFromText(cleanedRequest) || preferenceSnapshot.location || null;
      const fallbackBudget = parseBudgetFromMessage(cleanedRequest) || preferenceSnapshot.budget || null;
      logements = await findLogementRecommendations(profile || {}, {
        logementType: "colocation",
        ...(fallbackCity ? { location: fallbackCity } : {}),
        ...(fallbackBudget ? { budget: fallbackBudget } : {}),
      });
      const topMatch = matchResult?.topMatch ? normalizeMatchForChat(matchResult.topMatch) : null;
      const viewerName = resolveUserDisplayName(user, profile);
      if (!matches.length && !forceReply) {
        forceReply = logements.length
          ? "Aucun binôme compatible pour le moment 😕 Je te propose des colocations disponibles en attendant 👇"
          : "Aucun match compatible pour le moment 😕 on peut ajuster budget, ville ou style de vie.";
      } else if (matches.length > 0) {
        forceReply = await buildTopMatchRecommendation(
          topMatch || matches[0],
          matches,
          viewerName,
          responseStyle
        );
        forceReply = appendRecommendationFollowUp(forceReply);
        setConversationState(user.id, {
          lastQuestionType: "AFTER_MATCH_FOUND",
          lastMatches: matches,
          lastRoommateResults: matches.slice(0, 5),
          lastIntent: "MATCH_COLOCATION",
          lastSelectedProfile: matches[0]
            ? { target: "binome", userId: Number(matches[0].userId || 0) || null }
            : null,
        });
      }
    }

    let reply = forceReply;
    let aiUsed = false;
    if (!reply) {
      const aiResult = await aiAssistantService(cleanedRequest, {
        intent: effectiveIntent,
        profile,
        logements,
        matches,
        responseStyle,
      });
      reply = aiResult.reply;
      aiUsed = aiResult.aiUsed === true;
    }

    logAssistant("info", {
      intent,
      effectiveIntent,
      logements: logements.length,
      matches: matches.length,
      gemini: aiUsed,
      fallback: !aiUsed,
    });
    setConversationState(user.id, { lastIntent: effectiveIntent });

    const sanitizedResponse = sanitizeAssistantResponse(reply, responseStyle);
    console.log("sanitizedResponse:", sanitizedResponse);

    return await finalizeChat({
      reply: sanitizedResponse,
      logements,
      matches,
      intent,
      effectiveIntent,
      aiUsed,
      message: "Routage assistant effectué",
      data: {
        answer: sanitizedResponse,
        intent: effectiveIntent,
        aiUsed,
        responseStyle,
        cleanedMessage: cleanedRequest,
        context: {
          logements,
          matches,
        },
      },
    });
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

module.exports.__internals = {
  analyzeAssistantMessage,
  detectLanguageOverride,
  extractAdvancedCriteria,
  scoreAndRankLogements,
  parseAmenitiesFromMessage,
  parseLanguageControlFromMessage,
  detectAutoResponseStyle,
  detectResponseStyle,
  removeLanguageOverride,
  sanitizeAssistantResponse,
};
