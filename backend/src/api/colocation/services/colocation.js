"use strict";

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

const normalizeBudget = (value) => {
  if (value === undefined || value === null || value === "") return null;
  return Number(value);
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