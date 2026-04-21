"use strict";

const service = require("./ai.service");

async function chat(req, res, next) {
  try {
    const data = await service.chat(req.user.userId, req.body);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function recommendHousing(req, res, next) {
  try {
    const data = await service.recommendHousing(req.user.userId, req.body);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function recommendRoommates(req, res, next) {
  try {
    const data = await service.recommendRoommates(req.user.userId, req.body);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function compareProperties(req, res, next) {
  try {
    const data = await service.compareProperties(req.user.userId, req.body);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function generateMessage(req, res, next) {
  try {
    const data = await service.generateMessage(req.user.userId, req.body);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function analyzeListing(req, res, next) {
  try {
    const data = await service.analyzeListing(req.user.userId, req.body);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function recommendationHistory(req, res, next) {
  try {
    const data = await service.getRecommendationHistory(req.user.userId, req.query);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

module.exports = {
  chat,
  recommendHousing,
  recommendRoommates,
  compareProperties,
  generateMessage,
  analyzeListing,
  recommendationHistory,
};
