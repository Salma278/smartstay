"use strict";

const service = require("./admin.service");

function getReqMeta(req) {
  return {
    ip: req.ip,
    userAgent: req.headers["user-agent"] || null,
  };
}

async function dashboard(req, res, next) {
  try {
    const data = await service.dashboardSummary();
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function listUsers(req, res, next) {
  try {
    const data = await service.listUsers(req.query);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function getUser(req, res, next) {
  try {
    const data = await service.getUserById(Number(req.params.id));
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function updateUserStatus(req, res, next) {
  try {
    const data = await service.updateUserStatus(
      req.user.userId,
      Number(req.params.id),
      req.body,
      getReqMeta(req)
    );
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function deleteUser(req, res, next) {
  try {
    const data = await service.deleteUser(req.user.userId, Number(req.params.id), getReqMeta(req));
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function listProperties(req, res, next) {
  try {
    const data = await service.listProperties(req.query);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function validateProperty(req, res, next) {
  try {
    const data = await service.validateProperty(
      req.user.userId,
      Number(req.params.id),
      req.body,
      getReqMeta(req)
    );
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function updateProperty(req, res, next) {
  try {
    const data = await service.updateProperty(
      req.user.userId,
      Number(req.params.id),
      req.body,
      getReqMeta(req)
    );
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function deleteProperty(req, res, next) {
  try {
    const data = await service.deleteProperty(req.user.userId, Number(req.params.id), getReqMeta(req));
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function detectPropertyRisk(req, res, next) {
  try {
    const data = await service.analyzePropertyRisk(
      req.user.userId,
      Number(req.body.propertyId),
      getReqMeta(req)
    );
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function listRoommates(req, res, next) {
  try {
    const data = await service.listRoommates(req.query);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function deleteRoommate(req, res, next) {
  try {
    const data = await service.deleteRoommateProfile(
      req.user.userId,
      Number(req.params.id),
      getReqMeta(req)
    );
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function listConversations(req, res, next) {
  try {
    const data = await service.listConversations(req.query);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function deleteMessage(req, res, next) {
  try {
    const data = await service.removeMessage(req.user.userId, Number(req.params.id), getReqMeta(req));
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function moderateMessage(req, res, next) {
  try {
    const data = await service.moderateMessageContent(req.body.message);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function listAiLogs(req, res, next) {
  try {
    const data = await service.listAiLogs(req.query);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function listAiErrors(req, res, next) {
  try {
    const data = await service.listAiErrors(req.query);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function listReports(req, res, next) {
  try {
    const data = await service.listReports(req.query);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function resolveReport(req, res, next) {
  try {
    const data = await service.resolveReport(
      req.user.userId,
      Number(req.params.id),
      req.body,
      getReqMeta(req)
    );
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

module.exports = {
  dashboard,
  listUsers,
  getUser,
  updateUserStatus,
  deleteUser,
  listProperties,
  validateProperty,
  updateProperty,
  deleteProperty,
  detectPropertyRisk,
  listRoommates,
  deleteRoommate,
  listConversations,
  deleteMessage,
  moderateMessage,
  listAiLogs,
  listAiErrors,
  listReports,
  resolveReport,
};
