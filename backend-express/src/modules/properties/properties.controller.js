"use strict";

const service = require("./properties.service");

async function createProperty(req, res, next) {
  try {
    const data = await service.addProperty(req.user.userId, req.body);
    res.status(201).json({ success: true, data });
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

async function getProperty(req, res, next) {
  try {
    const data = await service.getPropertyById(Number(req.params.id));
    res.json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

async function addFavorite(req, res, next) {
  try {
    const data = await service.addFavorite(req.user.userId, Number(req.params.id));
    res.status(201).json({ success: true, data });
  } catch (error) {
    next(error);
  }
}

module.exports = {
  createProperty,
  listProperties,
  getProperty,
  addFavorite,
};
