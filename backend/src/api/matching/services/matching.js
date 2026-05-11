"use strict";

const conversationService = require("../../conversation/services/conversation");

const MATCH_TYPE_STUDENT = "student";
const MATCH_TYPE_LOGEMENT = "logement";

const STATUS_SUGGESTED = "suggested";
const STATUS_ACCEPTED = "accepted";
const STATUS_REJECTED = "rejected";
const STATUS_EXPIRED = "expired";
const APPROVED_LOGEMENT_STATUSES = ["approved", "APPROVED"];
const PUBLIC_LOGEMENT_WHERE = {
  moderationStatus: { $in: APPROVED_LOGEMENT_STATUSES },
  publicationPaymentStatus: "paid",
};

const MATCH_POPULATE = {
  student: {
    populate: ["user", "photo"],
  },
  matchedStudent: {
    populate: ["user", "photo"],
  },
  logement: {
    populate: {
      owner: {
        populate: ["user"],
      },
      images: true,
    },
  },
};

const normalizeNumber = (value) => {
  if (value === undefined || value === null || value === "") return null;
  const n = Number(value);
  return Number.isFinite(n) ? n : null;
};

const isPublicLogement = (logement) =>
  APPROVED_LOGEMENT_STATUSES.includes(logement?.moderationStatus) &&
  logement?.publicationPaymentStatus === "paid";

const clampScore = (value) => Math.max(0, Math.min(100, Math.round(value)));

const normalizeBudget = (value) => normalizeNumber(value);

const budgetCompatible = (studentBudget, logementPrice) => {
  const b = normalizeBudget(studentBudget);
  const p = normalizeBudget(logementPrice);

  if (b === null || p === null) {
    return 0;
  }

  if (p <= b) return 35;
  if (p <= b + 100) return 20;
  if (p <= b + 200) return 10;

  return 0;
};

const durationScore = (a, b) => {
  if (!a || !b) return 0;
  return a === b ? 20 : 0;
};

const cleanlinessScore = (a, b) => {
  if (!a || !b) return 0;
  return a === b ? 15 : 0;
};

const genderScore = (studentGender, preferredGender) => {
  if (!preferredGender || preferredGender === "any") return 10;
  if (!studentGender) return 0;
  return studentGender === preferredGender ? 15 : 0;
};

const boolPreferenceScore = (studentValue, expectedValue) => {
  if (expectedValue === undefined || expectedValue === null) return 0;
  return studentValue === expectedValue ? 10 : 0;
};

const studentCompatibilityScore = (studentA, studentB) => {
  let score = 0;

  const budgetA = normalizeBudget(studentA.budget);
  const budgetB = normalizeBudget(studentB.budget);

  if (budgetA !== null && budgetB !== null && Math.abs(budgetA - budgetB) <= 200) {
    score += 25;
  }

  if (studentA.gender && studentB.gender && studentA.gender === studentB.gender) {
    score += 15;
  }

  score += durationScore(studentA.duration, studentB.duration);

  if (studentA.smoking === studentB.smoking) {
    score += 10;
  }

  if (studentA.pets === studentB.pets) {
    score += 10;
  }

  score += cleanlinessScore(studentA.cleanliness, studentB.cleanliness);

  return clampScore(score);
};

const logementCompatibilityScore = (student, logement) => {
  let score = 0;

  score += budgetCompatible(student.budget, logement.price);
  score += durationScore(student.duration, logement.durationPreference);
  score += genderScore(student.gender, logement.preferredGender);
  score += boolPreferenceScore(student.smoking, logement.smokingAllowed);
  score += boolPreferenceScore(student.pets, logement.petsAllowed);
  score += cleanlinessScore(student.cleanliness, logement.cleanlinessLevel);

  if (logement.availableNow === true) {
    score += 10;
  }

  return clampScore(score);
};

const canonicalStudentPair = (firstStudentId, secondStudentId) => {
  const a = Number(firstStudentId);
  const b = Number(secondStudentId);

  if (Number.isNaN(a) || Number.isNaN(b)) {
    throw new Error("Identifiant étudiant invalide");
  }

  return a <= b
    ? { studentId: a, matchedStudentId: b }
    : { studentId: b, matchedStudentId: a };
};

const buildSyntheticMatchId = (matchType, studentId, targetId) => {
  if (matchType === MATCH_TYPE_STUDENT) {
    const { studentId: first, matchedStudentId: second } = canonicalStudentPair(studentId, targetId);
    return `student-match:${first}-${second}`;
  }

  return `student-logement:${Number(studentId)}-${Number(targetId)}`;
};

const parseMatchId = (matchId) => {
  if (!matchId) {
    throw new Error("Identifiant de match requis");
  }

  const raw = String(matchId).trim();

  if (/^[0-9]+$/.test(raw)) {
    return { type: "record", id: Number(raw) };
  }

  if (raw.startsWith("student-match:")) {
    const parts = raw.replace("student-match:", "").split("-");
    if (parts.length !== 2) {
      throw new Error("Identifiant de match étudiant invalide");
    }

    const studentId = Number(parts[0]);
    const matchedStudentId = Number(parts[1]);

    if (Number.isNaN(studentId) || Number.isNaN(matchedStudentId)) {
      throw new Error("Identifiant de match étudiant invalide");
    }

    return {
      type: MATCH_TYPE_STUDENT,
      studentId,
      matchedStudentId,
    };
  }

  if (raw.startsWith("student-logement:")) {
    const parts = raw.replace("student-logement:", "").split("-");
    if (parts.length !== 2) {
      throw new Error("Identifiant de match logement invalide");
    }

    const studentId = Number(parts[0]);
    const logementId = Number(parts[1]);

    if (Number.isNaN(studentId) || Number.isNaN(logementId)) {
      throw new Error("Identifiant de match logement invalide");
    }

    return {
      type: MATCH_TYPE_LOGEMENT,
      studentId,
      logementId,
    };
  }

  throw new Error("Format d'identifiant de match invalide");
};

const getFullUser = async (userId) => {
  return await strapi.db.query("plugin::users-permissions.user").findOne({
    where: { id: Number(userId) },
  });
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

const getStudentById = async (studentId) => {
  if (!studentId) {
    return null;
  }

  return await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { id: Number(studentId) },
    populate: ["user", "photo"],
  });
};

const getOwnerByUserId = async (userId) => {
  const owner = await strapi.db.query("api::owner.owner").findOne({
    where: { user: Number(userId) },
    populate: ["user"],
  });

  if (!owner) {
    throw new Error("Profil propriétaire introuvable");
  }

  return owner;
};

const getLogementById = async (logementId) => {
  if (!logementId) {
    throw new Error("logementId est requis");
  }

  const logement = await strapi.db.query("api::logement.logement").findOne({
    where: { id: Number(logementId), ...PUBLIC_LOGEMENT_WHERE },
    populate: {
      owner: {
        populate: ["user"],
      },
      images: true,
    },
  });

  if (!logement) {
    throw new Error("Logement introuvable");
  }

  return logement;
};

const getMatchingRecordById = async (recordId) => {
  const match = await strapi.db.query("api::matching.matching").findOne({
    where: { id: Number(recordId) },
    populate: MATCH_POPULATE,
  });

  if (!match) {
    throw new Error("Match introuvable");
  }

  return match;
};

const findStudentMatchRecord = async (studentId, matchedStudentId) => {
  const { studentId: firstId, matchedStudentId: secondId } = canonicalStudentPair(studentId, matchedStudentId);

  return await strapi.db.query("api::matching.matching").findOne({
    where: {
      matchType: MATCH_TYPE_STUDENT,
      student: firstId,
      matchedStudent: secondId,
    },
    populate: MATCH_POPULATE,
  });
};

const findLogementMatchRecord = async (studentId, logementId) => {
  return await strapi.db.query("api::matching.matching").findOne({
    where: {
      matchType: MATCH_TYPE_LOGEMENT,
      student: Number(studentId),
      logement: Number(logementId),
    },
    populate: MATCH_POPULATE,
  });
};

const findMatchRecord = async (matchIdentifier) => {
  if (matchIdentifier.type === "record") {
    return await getMatchingRecordById(matchIdentifier.id);
  }

  if (matchIdentifier.type === MATCH_TYPE_STUDENT) {
    return await findStudentMatchRecord(matchIdentifier.studentId, matchIdentifier.matchedStudentId);
  }

  if (matchIdentifier.type === MATCH_TYPE_LOGEMENT) {
    return await findLogementMatchRecord(matchIdentifier.studentId, matchIdentifier.logementId);
  }

  return null;
};

const buildMatchPayload = ({ matchType, score, status, studentId, matchedStudentId, logementId }) => {
  const payload = {
    matchType,
    score,
    status,
  };

  if (matchType === MATCH_TYPE_STUDENT) {
    const { studentId: canonicalStudentId, matchedStudentId: canonicalMatchedStudentId } = canonicalStudentPair(studentId, matchedStudentId);
    payload.student = canonicalStudentId;
    payload.matchedStudent = canonicalMatchedStudentId;
  } else {
    payload.student = Number(studentId);
    payload.logement = Number(logementId);
  }

  return payload;
};

const createMatchRecord = async (payload) => {
  return await strapi.entityService.create("api::matching.matching", {
    data: payload,
    populate: MATCH_POPULATE,
  });
};

const updateMatchRecord = async (match, data) => {
  return await strapi.entityService.update("api::matching.matching", match.id, {
    data,
    populate: MATCH_POPULATE,
  });
};

const ensureMatchRecord = async (parsedMatch, score, status) => {
  const existingMatch = await findMatchRecord(parsedMatch);
  const payload = {
    matchType: parsedMatch.type,
    score,
    status,
  };

  if (parsedMatch.type === MATCH_TYPE_STUDENT) {
    payload.student = parsedMatch.studentId;
    payload.matchedStudent = parsedMatch.matchedStudentId;
  } else {
    payload.student = parsedMatch.studentId;
    payload.logement = parsedMatch.logementId;
  }

  if (existingMatch) {
    const needsScoreUpdate = Number(existingMatch.score) !== score;
    const needsStatusUpdate = existingMatch.status !== status;
    if (needsScoreUpdate || needsStatusUpdate) {
      return await updateMatchRecord(existingMatch, {
        score,
        status,
      });
    }

    return existingMatch;
  }

  return await createMatchRecord(payload);
};

const buildParticipantKey = (participantIds, logementId = null) => {
  const uniqueIds = Array.from(
    new Set(
      participantIds
        .map((id) => Number(id))
        .filter((id) => Number.isFinite(id) && id > 0)
    )
  ).sort((a, b) => a - b);

  const parts = uniqueIds.map(String);
  if (logementId) {
    parts.unshift(`L${Number(logementId)}`);
  }

  return parts.join(":");
};

const getMatchConversation = async (match) => {
  if (match.matchType === MATCH_TYPE_LOGEMENT) {
    return await strapi.db.query("api::conversation.conversation").findOne({
      where: {
        student: match.student.id,
        logement: match.logement.id,
      },
      populate: {
        student: { populate: ["user"] },
        owner: { populate: ["user"] },
        participants: true,
        archivedBy: true,
        deletedBy: true,
      },
    });
  }

  const participantIds = [match.student.user?.id, match.matchedStudent.user?.id].filter(Boolean);
  if (participantIds.length < 2) {
    return null;
  }

  const participantKey = buildParticipantKey(participantIds);

  return await strapi.db.query("api::conversation.conversation").findOne({
    where: {
      participantKeys: participantKey,
    },
    populate: {
      student: { populate: ["user"] },
      owner: { populate: ["user"] },
      participants: true,
      archivedBy: true,
      deletedBy: true,
    },
  });
};

const getConversationParticipantIds = (conversation) => {
  const userIds = new Set();

  if (conversation.student?.user?.id) {
    userIds.add(conversation.student.user.id);
  }

  if (conversation.owner?.user?.id) {
    userIds.add(conversation.owner.user.id);
  }

  if (Array.isArray(conversation.participants)) {
    conversation.participants.forEach((participant) => {
      if (participant?.id) {
        userIds.add(participant.id);
      }
    });
  }

  return Array.from(userIds);
};

const restoreConversation = async (conversation, participantIds) => {
  if (!conversation || !conversation.id) {
    return null;
  }

  const updates = {};
  const disconnectPayload = participantIds.map((id) => ({ id }));

  updates.deletedBy = { disconnect: disconnectPayload };
  updates.archivedBy = { disconnect: disconnectPayload };

  return await strapi.entityService.update("api::conversation.conversation", conversation.id, {
    data: updates,
  });
};

const disableConversation = async (conversation, participantIds) => {
  if (!conversation || !conversation.id) {
    return null;
  }

  const connectPayload = participantIds.map((id) => ({ id }));

  return await strapi.entityService.update("api::conversation.conversation", conversation.id, {
    data: {
      deletedBy: {
        connect: connectPayload,
      },
    },
    populate: {
      student: { populate: ["user"] },
      owner: { populate: ["user"] },
      participants: true,
      archivedBy: true,
      deletedBy: true,
    },
  });
};

const archiveConversation = async (conversation, participantIds) => {
  if (!conversation || !conversation.id) {
    return null;
  }

  const connectPayload = participantIds.map((id) => ({ id }));

  return await strapi.entityService.update("api::conversation.conversation", conversation.id, {
    data: {
      archivedBy: {
        connect: connectPayload,
      },
    },
    populate: {
      student: { populate: ["user"] },
      owner: { populate: ["user"] },
      participants: true,
      archivedBy: true,
      deletedBy: true,
    },
  });
};

const buildMatchResult = (existingMatch, args) => {
  return {
    matchId: existingMatch ? String(existingMatch.id) : args.syntheticMatchId,
    status: existingMatch ? existingMatch.status : STATUS_SUGGESTED,
    matchType: args.matchType,
    score: args.score,
    student: args.student,
    matchedStudent: args.matchedStudent || null,
    logement: args.logement || null,
  };
};

const isUserAllowedOnMatch = async (match, userId) => {
  const normalizedUserId = Number(userId);
  if (match.matchType === MATCH_TYPE_STUDENT) {
    const studentUserId = match.student?.user?.id;
    const matchedUserId = match.matchedStudent?.user?.id;
    return normalizedUserId === studentUserId || normalizedUserId === matchedUserId;
  }

  const studentUserId = match.student?.user?.id;
  const ownerUserId = match.logement?.owner?.user?.id;
  return normalizedUserId === studentUserId || normalizedUserId === ownerUserId;
};

const refreshExistingMatchScore = async (match, score) => {
  if (!match || Number(match.score) === score) {
    return match;
  }

  return await updateMatchRecord(match, { score });
};

const collectExistingMatches = async (where) => {
  return await strapi.db.query("api::matching.matching").findMany({
    where,
    populate: MATCH_POPULATE,
  });
};

const findStudentMatches = async (userId, query = {}) => {
  const currentStudent = await getEtudiantByUserId(userId);

  const students = await strapi.db.query("api::etudiant.etudiant").findMany({
    where: {
      id: {
        $ne: currentStudent.id,
      },
    },
    populate: ["user", "photo"],
  });

  const existingMatches = await collectExistingMatches({
    matchType: MATCH_TYPE_STUDENT,
    $or: [{ student: currentStudent.id }, { matchedStudent: currentStudent.id }],
  });

  const matchMap = new Map();
  existingMatches.forEach((match) => {
    const key = buildSyntheticMatchId(MATCH_TYPE_STUDENT, match.student.id, match.matchedStudent.id);
    matchMap.set(key, match);
  });

  const result = await Promise.all(
    students.map(async (student) => {
      const score = studentCompatibilityScore(currentStudent, student);
      const syntheticMatchId = buildSyntheticMatchId(MATCH_TYPE_STUDENT, currentStudent.id, student.id);
      const existingMatch = matchMap.get(syntheticMatchId) || null;

      const refreshedMatch = existingMatch
        ? await refreshExistingMatchScore(existingMatch, score)
        : null;

      return buildMatchResult(refreshedMatch, {
        syntheticMatchId,
        matchType: MATCH_TYPE_STUDENT,
        score,
        student: currentStudent,
        matchedStudent: student,
      });
    })
  );

  const filtered = result.filter((item) => {
    if (!query.status) return true;
    return item.status === query.status;
  });

  return filtered.sort((a, b) => b.score - a.score);
};

const findLogementMatches = async (userId, query = {}) => {
  const currentStudent = await getEtudiantByUserId(userId);

  const logements = await strapi.db.query("api::logement.logement").findMany({
    where: PUBLIC_LOGEMENT_WHERE,
    populate: {
      images: true,
      owner: {
        populate: ["user"],
      },
    },
  });

  const availableLogements = logements.filter((logement) => {
    const ownerUserId = logement.owner?.user?.id;
    return ownerUserId !== Number(userId);
  });

  const existingMatches = await collectExistingMatches({
    matchType: MATCH_TYPE_LOGEMENT,
    student: currentStudent.id,
  });

  const matchMap = new Map();
  existingMatches.forEach((match) => {
    const key = buildSyntheticMatchId(MATCH_TYPE_LOGEMENT, currentStudent.id, match.logement.id);
    matchMap.set(key, match);
  });

  const result = await Promise.all(
    availableLogements.map(async (logement) => {
      const score = logementCompatibilityScore(currentStudent, logement);
      const syntheticMatchId = buildSyntheticMatchId(MATCH_TYPE_LOGEMENT, currentStudent.id, logement.id);
      const existingMatch = matchMap.get(syntheticMatchId) || null;

      const refreshedMatch = existingMatch
        ? await refreshExistingMatchScore(existingMatch, score)
        : null;

      return buildMatchResult(refreshedMatch, {
        syntheticMatchId,
        matchType: MATCH_TYPE_LOGEMENT,
        score,
        student: currentStudent,
        logement,
      });
    })
  );

  const filtered = result.filter((item) => {
    if (!query.status) return true;
    return item.status === query.status;
  });

  return filtered.sort((a, b) => b.score - a.score);
};

const listMatches = async (userId, query = {}) => {
  const fullUser = await getFullUser(userId);
  if (!fullUser) {
    throw new Error("Utilisateur introuvable");
  }

  const normalizedRole = String(fullUser.user_role || "").trim().toLowerCase();
  const requestedStatus = query.status;
  const requestedType = query.matchType;

  if (normalizedRole === "student") {
    const studentMatches = await findStudentMatches(userId, query);
    const logementMatches = await findLogementMatches(userId, query);

    const allMatches = [...studentMatches, ...logementMatches];

    const filteredByType = requestedType
      ? allMatches.filter((match) => match.matchType === requestedType)
      : allMatches;

    const filteredByStatus = requestedStatus
      ? filteredByType.filter((match) => match.status === requestedStatus)
      : filteredByType;

    return filteredByStatus.sort((a, b) => b.score - a.score);
  }

  if (normalizedRole === "owner") {
    const owner = await getOwnerByUserId(userId);
    const logements = await strapi.db.query("api::logement.logement").findMany({
      where: { owner: owner.id, ...PUBLIC_LOGEMENT_WHERE },
      populate: {
        images: true,
        owner: {
          populate: ["user"],
        },
      },
    });

    if (!logements.length) {
      return [];
    }

    const students = await strapi.db.query("api::etudiant.etudiant").findMany({
      populate: ["user", "photo"],
    });

    const existingMatches = await collectExistingMatches({
      matchType: MATCH_TYPE_LOGEMENT,
      logement: { $in: logements.map((logement) => logement.id) },
    });

    const matchMap = new Map();
    existingMatches.forEach((match) => {
      const key = buildSyntheticMatchId(MATCH_TYPE_LOGEMENT, match.student.id, match.logement.id);
      matchMap.set(key, match);
    });

    const allMatches = [];

    for (const logement of logements) {
      for (const student of students) {
        const studentUserId = student.user?.id;
        const ownerUserId = logement.owner?.user?.id;

        if (!studentUserId || !ownerUserId || studentUserId === ownerUserId) {
          continue;
        }

        const score = logementCompatibilityScore(student, logement);
        const syntheticMatchId = buildSyntheticMatchId(MATCH_TYPE_LOGEMENT, student.id, logement.id);
        const existingMatch = matchMap.get(syntheticMatchId) || null;

        const refreshedMatch = existingMatch
          ? await refreshExistingMatchScore(existingMatch, score)
          : null;

        const matchItem = buildMatchResult(refreshedMatch, {
          syntheticMatchId,
          matchType: MATCH_TYPE_LOGEMENT,
          score,
          student,
          logement,
        });

        if (requestedStatus && matchItem.status !== requestedStatus) {
          continue;
        }

        allMatches.push(matchItem);
      }
    }

    const filteredByType = requestedType
      ? allMatches.filter((match) => match.matchType === requestedType)
      : allMatches;

    return filteredByType.sort((a, b) => b.score - a.score);
  }

  throw new Error("Accès non autorisé au matching");
};

const getMatchIdentity = async (matchId) => {
  const parsed = parseMatchId(matchId);

  if (parsed.type === "record") {
    const record = await getMatchingRecordById(parsed.id);
    return { record };
  }

  if (parsed.type === MATCH_TYPE_STUDENT) {
    const studentA = await getStudentById(parsed.studentId);
    const studentB = await getStudentById(parsed.matchedStudentId);

    if (!studentA || !studentB) {
      throw new Error("Étudiant du matching introuvable");
    }

    const existing = await findStudentMatchRecord(parsed.studentId, parsed.matchedStudentId);
    return {
      record: existing,
      parsed,
      studentA,
      studentB,
      score: studentCompatibilityScore(studentA, studentB),
    };
  }

  if (parsed.type === MATCH_TYPE_LOGEMENT) {
    const student = await getStudentById(parsed.studentId);
    const logement = await getLogementById(parsed.logementId);

    if (!student || !logement) {
      throw new Error("Match logement introuvable");
    }

    const existing = await findLogementMatchRecord(parsed.studentId, parsed.logementId);
    return {
      record: existing,
      parsed,
      student,
      logement,
      score: logementCompatibilityScore(student, logement),
    };
  }

  throw new Error("Identifiant de match invalide");
};

const getConversationUsersForMatch = (match) => {
  if (match.matchType === MATCH_TYPE_STUDENT) {
    return [match.student.user.id, match.matchedStudent.user.id].filter(Boolean);
  }

  const studentId = match.student.user?.id;
  const ownerId = match.logement.owner?.user?.id;
  return [studentId, ownerId].filter(Boolean);
};

const createOrRestoreConversation = async (match, userId) => {
  if (match.matchType === MATCH_TYPE_STUDENT) {
    const currentUserId = Number(userId);
    const otherUserId = match.student.user.id === currentUserId ? match.matchedStudent.user.id : match.student.user.id;

    const conversation = await conversationService.createConversation(
      { id: currentUserId },
      { participants: [otherUserId] }
    );

    await restoreConversation(conversation, [currentUserId, otherUserId]);
    return conversation;
  }

  const currentUserId = Number(userId);
  const studentUserId = match.student.user.id;
  const ownerUserId = match.logement.owner?.user?.id;

  const createData = {
    logementId: match.logement.id,
  };

  if (currentUserId === ownerUserId) {
    createData.studentUserId = studentUserId;
  }

  const conversation = await conversationService.createConversation(
    { id: currentUserId },
    createData
  );

  await restoreConversation(conversation, [studentUserId, ownerUserId]);
  return conversation;
};

const resolveMatchAction = async (userId, matchId, action) => {
  const identity = await getMatchIdentity(matchId);
  const matchRecord = identity.record;
  const parsed = identity.parsed;

  let match = matchRecord;

  if (!match) {
    if (!parsed) {
      throw new Error("Impossible de résoudre le match");
    }

    if (parsed.type === MATCH_TYPE_STUDENT) {
      const payload = buildMatchPayload({
        matchType: MATCH_TYPE_STUDENT,
        studentId: parsed.studentId,
        matchedStudentId: parsed.matchedStudentId,
        score: identity.score,
        status: STATUS_SUGGESTED,
      });
      match = await createMatchRecord(payload);
    } else {
      const payload = buildMatchPayload({
        matchType: MATCH_TYPE_LOGEMENT,
        studentId: parsed.studentId,
        logementId: parsed.logementId,
        score: identity.score,
        status: STATUS_SUGGESTED,
      });
      match = await createMatchRecord(payload);
    }
  }

  if (!(await isUserAllowedOnMatch(match, userId))) {
    throw new Error("Accès refusé au match");
  }

  if (action === "accept" && match.matchType === MATCH_TYPE_LOGEMENT && !isPublicLogement(match.logement)) {
    throw new Error("Ce logement n'est pas activé pour le matching");
  }

  const newStatus = action === "accept" ? STATUS_ACCEPTED : action === "reject" ? STATUS_REJECTED : STATUS_EXPIRED;

  match = await updateMatchRecord(match, {
    status: newStatus,
    score: identity.score !== undefined ? identity.score : Number(match.score) || 0,
  });

  return { match, parsed, identity };
};

const acceptMatch = async (userId, matchId) => {
  const { match } = await resolveMatchAction(userId, matchId, "accept");
  const conversation = await createOrRestoreConversation(match, userId);

  return {
    ...match,
    conversation,
  };
};

const rejectMatch = async (userId, matchId) => {
  const { match } = await resolveMatchAction(userId, matchId, "reject");
  const conversation = await getMatchConversation(match);
  if (conversation) {
    await disableConversation(conversation, getConversationUsersForMatch(match));
  }

  return match;
};

const expireMatch = async (userId, matchId) => {
  const { match } = await resolveMatchAction(userId, matchId, "expire");
  const conversation = await getMatchConversation(match);
  if (conversation) {
    await archiveConversation(conversation, getConversationUsersForMatch(match));
  }

  return match;
};

module.exports = {
  findStudentMatches,
  findLogementMatches,
  listMatches,
  acceptMatch,
  rejectMatch,
  expireMatch,
};
