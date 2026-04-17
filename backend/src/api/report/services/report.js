"use strict";

const REPORT_ENTITY = "api::report.report";
const REPORT_POPULATE = ["reported_by", "reported_user", "logement", "conversation", "message"];
const REPORT_TYPES = [
  "FAKE_LOGEMENT",
  "INAPPROPRIATE_CONTENT",
  "SCAM_SUSPECTED",
  "ABUSIVE_BEHAVIOR",
  "SPAM",
  "FAKE_PROFILE",
  "OTHER",
];
const REPORT_STATUSES = ["pending", "in_review", "resolved", "rejected"];
const TARGET_ENTITIES = {
  logement: "api::logement.logement",
  reported_user: "plugin::users-permissions.user",
  conversation: "api::conversation.conversation",
  message: "api::message.message",
};

const normalizeString = (value) => {
  if (value === undefined || value === null) {
    return null;
  }

  const normalized = String(value).trim();
  return normalized.length ? normalized : null;
};

const toNumber = (value) => {
  const number = Number(value);
  return Number.isFinite(number) ? number : null;
};

const getRoleName = (user) => {
  if (!user) {
    return "";
  }

  return String(user.role?.name || user.user_role || "").trim().toLowerCase();
};

const isAdminUser = (user) => getRoleName(user) === "admin";

const getReportById = async (reportId) => {
  return await strapi.db.query(REPORT_ENTITY).findOne({
    where: { id: Number(reportId) },
    populate: REPORT_POPULATE,
  });
};

const ensureTargetEntityExists = async (targetKey, targetId) => {
  const entityUid = TARGET_ENTITIES[targetKey];
  if (!entityUid) {
    throw new Error("Cible de signalement invalide");
  }

  const entity = await strapi.db.query(entityUid).findOne({
    where: { id: Number(targetId) },
  });

  if (!entity) {
    throw new Error(`Cible de signalement introuvable: ${targetKey}`);
  }
};

module.exports = {
  async create(userId, data) {
    if (!data || typeof data !== "object") {
      throw new Error("Données de signalement invalides");
    }

    const title = normalizeString(data.title);
    const reason = normalizeString(data.reason || data.message);
    const type = normalizeString(data.type);
    const targetValues = {
      logement: toNumber(data.logement),
      reported_user: toNumber(data.reported_user || data.reportedUser),
      conversation: toNumber(data.conversation),
      message: toNumber(data.message),
    };

    if (!type || !REPORT_TYPES.includes(type)) {
      throw new Error(`Type de signalement invalide. Types autorisés: ${REPORT_TYPES.join(", ")}`);
    }

    if (!reason) {
      throw new Error("La raison du signalement est requise");
    }

    const selectedTargets = Object.entries(targetValues).filter(([, value]) => value !== null);
    if (selectedTargets.length !== 1) {
      throw new Error("Un signalement doit cibler exactement un logement, un utilisateur, une conversation ou un message");
    }

    const [targetKey, targetId] = selectedTargets[0];
    await ensureTargetEntityExists(targetKey, targetId);

    const createData = {
      reason,
      type,
      status: "pending",
      reported_by: Number(userId),
      [targetKey]: Number(targetId),
    };

    if (title) {
      createData.title = title;
    }

    return await strapi.entityService.create(REPORT_ENTITY, {
      data: createData,
      populate: REPORT_POPULATE,
    });
  },

  async getMyReports(userId) {
    const reports = await strapi.db.query(REPORT_ENTITY).findMany({
      where: { reported_by: Number(userId) },
      populate: REPORT_POPULATE,
      orderBy: { createdAt: "desc" },
    });

    return {
      total: reports.length,
      reports,
    };
  },

  async findOne(reportId, user) {
    const report = await getReportById(reportId);
    if (!report) {
      throw new Error("Signalement introuvable");
    }

    if (isAdminUser(user)) {
      return report;
    }

    if (!report.reported_by || report.reported_by.id !== Number(user.id)) {
      throw new Error("Vous n'êtes pas autorisé à voir ce signalement");
    }

    return report;
  },

  async findOneAdmin(reportId) {
    const report = await getReportById(reportId);
    if (!report) {
      throw new Error("Signalement introuvable");
    }

    return report;
  },

  async delete(userId, reportId) {
    const report = await getReportById(reportId);
    if (!report) {
      throw new Error("Signalement introuvable");
    }

    if (!report.reported_by || report.reported_by.id !== Number(userId)) {
      throw new Error("Vous ne pouvez supprimer que vos propres signalements");
    }

    if (report.status !== "pending") {
      throw new Error("Vous ne pouvez supprimer que les signalements en statut pending");
    }

    await strapi.entityService.delete(REPORT_ENTITY, report.id);

    return {
      deleted: true,
      reportId: report.id,
    };
  },

  async find() {
    const reports = await strapi.db.query(REPORT_ENTITY).findMany({
      populate: REPORT_POPULATE,
      orderBy: { createdAt: "desc" },
    });

    return {
      total: reports.length,
      reports,
    };
  },

  async updateStatus(reportId, data) {
    const report = await getReportById(reportId);
    if (!report) {
      throw new Error("Signalement introuvable");
    }

    if (!data || typeof data !== "object") {
      throw new Error("Données de mise à jour invalides");
    }

    const status = normalizeString(data.status);
    if (!status || !REPORT_STATUSES.includes(status)) {
      throw new Error(`Statut invalide. Statuts autorisés: ${REPORT_STATUSES.join(", ")}`);
    }

    const updatedReport = await strapi.entityService.update(REPORT_ENTITY, report.id, {
      data: { status },
      populate: REPORT_POPULATE,
    });

    return updatedReport;
  },

  async resolve(reportId, data) {
    const report = await getReportById(reportId);
    if (!report) {
      throw new Error("Signalement introuvable");
    }

    const adminComment = normalizeString(data.adminComment || data.admin_comment);
    const updatedReport = await strapi.entityService.update(REPORT_ENTITY, report.id, {
      data: {
        status: "resolved",
        admin_comment: adminComment,
      },
      populate: REPORT_POPULATE,
    });

    return updatedReport;
  },

  async adminDelete(reportId) {
    const report = await getReportById(reportId);
    if (!report) {
      throw new Error("Signalement introuvable");
    }

    await strapi.entityService.delete(REPORT_ENTITY, report.id);

    return {
      deleted: true,
      reportId: report.id,
    };
  },
};
