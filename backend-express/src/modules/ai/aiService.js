"use strict";

const { parseQuery } = require("./parser");
const { recommendProperties, compareTwoProperties, analyzeListing } = require("./recommendation");
const {
  generateNaturalResponse,
  generateComparisonResponse,
  generateReliabilityResponse,
} = require("./responseGenerator");

function buildHousingReply({ properties, query, knownCities, limit = 5 }) {
  const { parsed, results } = recommendProperties(properties, query, {
    knownCities,
    strict: true,
    limit,
  });

  return {
    parsed,
    results,
    text: generateNaturalResponse(query, results),
  };
}

function buildComparisonReply({ propertyA, propertyB, query = "" }) {
  const parsed = parseQuery(query);
  const comparison = compareTwoProperties(propertyA, propertyB, parsed);
  return {
    parsed,
    comparison,
    text: generateComparisonResponse(comparison),
  };
}

function buildReliabilityReply({ property }) {
  const analysis = analyzeListing(property);
  return {
    analysis,
    text: generateReliabilityResponse(analysis),
  };
}

module.exports = {
  parseQuery,
  buildHousingReply,
  buildComparisonReply,
  buildReliabilityReply,
  analyzeListing,
};

