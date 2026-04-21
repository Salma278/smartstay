"use strict";

const service = require("./roommates.service");

async function createOrUpdateProfile(req, res, next) {
  try {
    const data = await service.upsertRoommateProfile(req.user.userId, req.body);
    res.status(201).json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function search(req, res, next) {
  try {
    const data = await service.searchRoommates(req.user.userId, req.query);
    await service.saveRoommateMatches(req.user.userId, data);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

module.exports = {
  createOrUpdateProfile,
  search,
};
