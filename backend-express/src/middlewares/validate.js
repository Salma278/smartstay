"use strict";

const { AppError } = require("../utils/appError");

function validate(schema, source = "body") {
  return (req, _res, next) => {
    const payload = req[source];
    const { error, value } = schema.validate(payload, {
      abortEarly: false,
      stripUnknown: true,
    });

    if (error) {
      return next(
        new AppError(
          "Données invalides",
          400,
          error.details.map((d) => d.message)
        )
      );
    }

    req[source] = value;
    return next();
  };
}

module.exports = { validate };
