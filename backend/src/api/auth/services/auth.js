"use strict";

const { sendSmartStayEmail } = require("../../../utils/email");
const {
  validatePasswordOrThrow,
} = require("../../../utils/password-policy");

const RESET_CODE_TTL_MS = 15 * 60 * 1000;

const normalizeEmail = (email) => email.toLowerCase().trim();

const generateResetCode = () =>
  String(Math.floor(100000 + Math.random() * 900000));

const serializeResetCodePayload = (code) =>
  JSON.stringify({
    code,
    expiresAt: Date.now() + RESET_CODE_TTL_MS,
  });

const parseResetCodePayload = (value) => {
  if (!value || typeof value !== "string") {
    return null;
  }

  try {
    const parsed = JSON.parse(value);
    if (!parsed?.code || !parsed?.expiresAt) {
      return null;
    }

    return {
      code: String(parsed.code),
      expiresAt: Number(parsed.expiresAt),
    };
  } catch (error) {
    return null;
  }
};

const ensureResetCodeIsValid = (user, code) => {
  const payload = parseResetCodePayload(user?.resetPasswordToken);

  if (!payload) {
    throw new Error("Aucun code de réinitialisation actif");
  }

  if (payload.expiresAt < Date.now()) {
    throw new Error("Le code de réinitialisation a expiré");
  }

  if (payload.code !== String(code || "").trim()) {
    throw new Error("Code de réinitialisation invalide");
  }

  return payload;
};

const syncPresenceQuietly = async (method, userId) => {
  try {
    const presenceService = strapi.service("api::presence.presence");
    if (presenceService && typeof presenceService[method] === "function") {
      await presenceService[method](Number(userId));
    }
  } catch (error) {
    strapi.log.warn(`Synchronisation présence ignorée (${method})`, error);
  }
};

module.exports = {
  async loginUser({ email, password, identifier }) {
    const loginValue = (email || identifier || "").toLowerCase().trim();

    if (!loginValue || !password) {
      throw new Error("Email/identifier et mot de passe requis");
    }

    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: {
          $or: [{ email: loginValue }, { username: loginValue }],
        },
        populate: ["role"],
      });

    if (!user) {
      throw new Error("Utilisateur non trouvé");
    }

    const valid = await strapi.plugins[
      "users-permissions"
    ].services.user.validatePassword(password, user.password);

    if (!valid) {
      throw new Error("Mot de passe incorrect");
    }

    if (user.blocked) {
      throw new Error("Compte bloqué");
    }

    const normalizedRole = String(user.user_role || "").trim().toLowerCase();
    const normalizedAdminStatus = String(user.admin_status || "active").trim().toLowerCase();
    if ((normalizedRole === "admin" || normalizedRole === "super_admin") && normalizedAdminStatus === "inactive") {
      throw new Error("Compte administrateur désactivé");
    }

    const now = new Date();
    await strapi.db.query("plugin::users-permissions.user").update({
      where: { id: Number(user.id) },
      data: {
        is_online: true,
        last_login_at: now,
        last_heartbeat_at: now,
      },
    });
    await syncPresenceQuietly("heartbeat", user.id);

    const jwt = strapi.plugins["users-permissions"].services.jwt.issue({
      id: user.id,
    });

    return {
      jwt,
      user,
    };
  },

  async logoutUser(userId) {
    const now = new Date();

    await strapi.db.query("plugin::users-permissions.user").update({
      where: { id: Number(userId) },
      data: {
        is_online: false,
        last_logout_at: now,
        last_seen_at: now,
      },
    });
    await syncPresenceQuietly("setOffline", userId);

    return { message: "Déconnexion réussie" };
  },

  async forgotPassword(email) {
    const normalizedEmail = normalizeEmail(email);

    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({ where: { email: normalizedEmail } });

    if (!user || !["student", "owner", "admin", "super_admin"].includes(user.user_role)) {
      return {
        message:
          "Si un compte existe avec cette adresse email, un code de réinitialisation a été envoyé",
      };
    }

    const code = generateResetCode();

    await strapi.db.query("plugin::users-permissions.user").update({
      where: { id: user.id },
      data: { resetPasswordToken: serializeResetCodePayload(code) },
    });

    const profileLabel =
      user.user_role === "owner"
        ? "propriétaire"
        : user.user_role === "student"
        ? "étudiant"
        : "administrateur";
    const expiresInMinutes = Math.round(RESET_CODE_TTL_MS / 60000);

    await sendSmartStayEmail({
      to: normalizedEmail,
      subject: "Code de réinitialisation SmartStay",
      preheader: "Code OTP pour réinitialiser votre mot de passe",
      badge: "Sécurité SmartStay",
      title: "Réinitialisation du mot de passe",
      greeting: `Bonjour ${user.username},`,
      intro:
        "Nous avons reçu une demande de réinitialisation de mot de passe pour votre compte.",
      highlights: [
        `Code de vérification: ${code}`,
        `Durée de validité: ${expiresInMinutes} minutes`,
        `Type de compte: ${profileLabel}`,
      ],
      note: "Si vous n'êtes pas à l'origine de cette demande, vous pouvez ignorer cet email.",
      footer: "SmartStay • Sécurité & protection des comptes",
    });

    return {
      message:
        "Si un compte existe avec cette adresse email, un code de réinitialisation a été envoyé",
    };
  },

  async verifyResetCode(email, code) {
    const normalizedEmail = normalizeEmail(email);

    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { email: normalizedEmail },
      });

    if (!user) {
      throw new Error("Utilisateur non trouvé");
    }

    ensureResetCodeIsValid(user, code);

    return { message: "Code vérifié" };
  },

  async resetPassword(email, code, password) {
    const normalizedEmail = normalizeEmail(email);
    const normalizedPassword = validatePasswordOrThrow(password);

    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { email: normalizedEmail },
      });

    if (!user) {
      throw new Error("Utilisateur non trouvé");
    }

    ensureResetCodeIsValid(user, code);

    await strapi.plugins["users-permissions"].services.user.edit(user.id, {
      password: normalizedPassword,
    });

    await strapi.db.query("plugin::users-permissions.user").update({
      where: { id: user.id },
      data: { resetPasswordToken: null },
    });

    return { message: "Mot de passe réinitialisé" };
  },

  async changePassword(userId, oldPassword, newPassword) {
    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({ where: { id: userId } });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const valid = await strapi.plugins[
      "users-permissions"
    ].services.user.validatePassword(oldPassword, user.password);

    if (!valid) {
      throw new Error("Ancien mot de passe incorrect");
    }

    const normalizedPassword = validatePasswordOrThrow(newPassword);

    await strapi.plugins["users-permissions"].services.user.edit(userId, {
      password: normalizedPassword,
    });

    return { message: "Mot de passe modifié" };
  },

  async getMe(userId) {
    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { id: userId },
        populate: ["role"],
      });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: userId },
      populate: ["user"],
    });

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { user: userId },
      populate: ["user"],
    });

    return {
      user,
      profile: etudiant || owner || null,
    };
  },

  async updateProfile(userId, profileData) {
    const normalizeEmail = (value) => value.trim().toLowerCase();
    const isValidEmail = (value) =>
      /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
    const isValidUsername = (value) =>
      typeof value === "string" && value.trim().length >= 3 && value.trim().length <= 100;
    const isValidPhone = (value) =>
      typeof value === "string" && /^[+]?[-0-9\s().]{7,25}$/.test(value);
    const isValidAddress = (value) =>
      typeof value === "string" && value.trim().length >= 3 && value.trim().length <= 200;

    if (!profileData || typeof profileData !== "object") {
      throw new Error("Données de profil invalides");
    }

    const forbiddenFields = [
      "role",
      "roles",
      "blocked",
      "confirmed",
      "confirmationToken",
      "resetPasswordToken",
      "provider",
      "password",
      "isActive",
      "emailConfirmed",
      "createdAt",
      "updatedAt",
      "id",
      "uid",
      "type",
    ];

    const forbiddenUsed = Object.keys(profileData).filter((key) =>
      forbiddenFields.includes(key)
    );

    if (forbiddenUsed.length > 0) {
      throw new Error(
        `Modification des champs sensibles interdite : ${forbiddenUsed.join(", ")}`
      );
    }

    const { username, email, address, phone } = profileData;
    const payload = {
      username: username?.trim(),
      email: email ? normalizeEmail(email) : undefined,
      address: address?.trim(),
      phone: phone?.trim(),
    };

    if (
      payload.username === undefined &&
      payload.email === undefined &&
      payload.address === undefined &&
      payload.phone === undefined
    ) {
      throw new Error("Aucune donnée de mise à jour fournie");
    }

    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { id: userId },
      });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const userUpdates = {};

    if (payload.username !== undefined) {
      if (!isValidUsername(payload.username)) {
        throw new Error("Le nom d'utilisateur doit contenir entre 3 et 100 caractères");
      }

      if (payload.username !== user.username) {
        const existingUsername = await strapi.db
          .query("plugin::users-permissions.user")
          .findOne({
            where: { username: payload.username },
          });

        if (existingUsername) {
          throw new Error("Nom d'utilisateur déjà utilisé");
        }
      }

      userUpdates.username = payload.username;
    }

    if (payload.email !== undefined) {
      if (!isValidEmail(payload.email)) {
        throw new Error("Email invalide");
      }

      if (payload.email !== user.email) {
        const existingEmail = await strapi.db
          .query("plugin::users-permissions.user")
          .findOne({
            where: { email: payload.email },
          });

        if (existingEmail) {
          throw new Error("Email déjà utilisé");
        }
      }

      userUpdates.email = payload.email;
    }

    if (payload.address !== undefined && !isValidAddress(payload.address)) {
      throw new Error("L'adresse doit contenir entre 3 et 200 caractères");
    }

    if (payload.phone !== undefined && !isValidPhone(payload.phone)) {
      throw new Error("Numéro de téléphone invalide");
    }

    const updatedUser = await strapi.db
      .query("plugin::users-permissions.user")
      .update({
        where: { id: userId },
        data: {
          username: userUpdates.username || user.username,
          email: userUpdates.email || user.email,
        },
      });

    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: userId },
      populate: ["user"],
    });

    const owner = await strapi.db.query("api::owner.owner").findOne({
      where: { user: userId },
      populate: ["user"],
    });

    const profileOwner = etudiant || owner;
    let updatedProfile = null;

    if ((payload.address !== undefined || payload.phone !== undefined) && !profileOwner) {
      throw new Error("Profil étudiant/propriétaire introuvable pour mise à jour");
    }

    if (etudiant) {
      updatedProfile = await strapi.db
        .query("api::etudiant.etudiant")
        .update({
          where: { id: etudiant.id },
          data: {
            address: payload.address ?? etudiant.address,
            phone: payload.phone ?? etudiant.phone,
          },
          populate: ["user"],
        });
    } else if (owner) {
      updatedProfile = await strapi.db
        .query("api::owner.owner")
        .update({
          where: { id: owner.id },
          data: {
            address: payload.address ?? owner.address,
            phone: payload.phone ?? owner.phone,
          },
          populate: ["user"],
        });
    }

    return {
      user: updatedUser,
      profile: updatedProfile,
    };
  },
};
