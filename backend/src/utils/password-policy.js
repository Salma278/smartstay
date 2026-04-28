"use strict";

const PASSWORD_MIN_LENGTH = 8;

const PASSWORD_POLICY_MESSAGE =
  "Le mot de passe doit contenir au moins 8 caractères, une majuscule, un chiffre et un caractère spécial (ex: / ou *)";

const normalizePassword = (password) => String(password || "").trim();

const hasUppercase = (password) => /[A-Z]/.test(password);
const hasDigit = (password) => /\d/.test(password);
const hasSpecialCharacter = (password) =>
  /[^A-Za-z0-9]/.test(password);

const validatePasswordOrThrow = (password) => {
  const normalizedPassword = normalizePassword(password);

  if (
    normalizedPassword.length < PASSWORD_MIN_LENGTH ||
    !hasUppercase(normalizedPassword) ||
    !hasDigit(normalizedPassword) ||
    !hasSpecialCharacter(normalizedPassword)
  ) {
    throw new Error(PASSWORD_POLICY_MESSAGE);
  }

  return normalizedPassword;
};

module.exports = {
  PASSWORD_MIN_LENGTH,
  PASSWORD_POLICY_MESSAGE,
  validatePasswordOrThrow,
};
