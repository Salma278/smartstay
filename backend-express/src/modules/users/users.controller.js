"use strict";

const usersService = require("./users.service");

async function getMe(req, res, next) {
  try {
    const data = await usersService.getMyProfile(req.user.userId);
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

module.exports = {
  getMe,
};
