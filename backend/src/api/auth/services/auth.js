  "use strict";

const jwt = require("jsonwebtoken");
const crypto = require("crypto");

const JWT_SECRET = process.env.JWT_SECRET || "secret";
const { sendEmail } = require("../../../utils/email");

module.exports = {
  // REGISTER PUBLIC => STUDENT SEULEMENT
  async registerStudent({
    username,
    email,
    password,
    phone,
    address,
    nom,
    prenom,
    budget,
    preferences,
    duration,
    user_role,
  }) {
    if (!email || !password) {
      throw new Error("email et password sont requis");
    }

    // Refuser toute inscription publique non-student
    if (user_role && user_role !== "student") {
      throw new Error("Inscription publique autorisée uniquement pour student");
    }

    const normalizedEmail = email.toLowerCase().trim();

    const existingEmail = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({ where: { email: normalizedEmail } });

    if (existingEmail) {
      throw new Error("Email déjà existant");
    }

    const role = await strapi.db
      .query("plugin::users-permissions.role")
      .findOne({ where: { type: "authenticated" } });

    if (!role) {
      throw new Error("Rôle authenticated introuvable");
    }

    const baseUsername =
      username && username.trim()
        ? username.trim()
        : normalizedEmail.split("@")[0];

    let generatedUsername = `${baseUsername}_${Date.now()}`;

    let usernameExists = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({ where: { username: generatedUsername } });

    while (usernameExists) {
      generatedUsername = `${baseUsername}_${Date.now()}_${Math.floor(
        Math.random() * 10000
      )}`;

      usernameExists = await strapi.db
        .query("plugin::users-permissions.user")
        .findOne({ where: { username: generatedUsername } });
    }

    const user = await strapi.plugins["users-permissions"].services.user.add({
      username: generatedUsername,
      email: normalizedEmail,
      password,
      role: role.id,
      confirmed: true,
      blocked: false,
      user_role: "student",
    });

    try {
      await strapi.entityService.create("api::etudiant.etudiant", {
        data: {
          nom: nom || null,
          prenom: prenom || null,
          address: address || null,
          phone: phone || null,
          budget: budget || null,
          preferences: preferences || null,
          duration: duration || null,
          user: user.id,
        },
      });
    } catch (err) {
      await strapi.db.query("plugin::users-permissions.user").delete({
        where: { id: user.id },
      });

      throw new Error("Erreur création profil étudiant");
    }

    const token = jwt.sign(
      { id: user.id, role: user.user_role },
      JWT_SECRET,
      { expiresIn: "7d" }
    );

    return {
      message: "Compte étudiant créé avec succès",
      token,
      user,
    };
  },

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

    const token = jwt.sign(
      { id: user.id, role: user.user_role },
      JWT_SECRET,
      { expiresIn: "7d" }
    );

    return { token, user };
  },

  async forgotPassword(email) {
    const normalizedEmail = email.toLowerCase().trim();

    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({ where: { email: normalizedEmail } });

    if (!user) {
      throw new Error("Utilisateur non trouvé");
    }

    const token = crypto.randomBytes(32).toString("hex");

    await strapi.db.query("plugin::users-permissions.user").update({
      where: { id: user.id },
      data: { resetPasswordToken: token },
    });

    const resetLink = `http://localhost:3000/reset-password?token=${token}`;

    await sendEmail(
      normalizedEmail,
      "Réinitialisation du mot de passe",
      `Bonjour ${user.username},

Cliquez sur ce lien pour réinitialiser votre mot de passe :
${resetLink}`
    );

    return { message: "Email envoyé" };
  },

  async resetPassword(token, password) {
    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { resetPasswordToken: token },
      });

    if (!user) {
      throw new Error("Token invalide");
    }

    await strapi.plugins["users-permissions"].services.user.edit(user.id, {
      password,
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

    await strapi.plugins["users-permissions"].services.user.edit(userId, {
      password: newPassword,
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

  async updateProfile(userId, { username, email, address, phone }) {
    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { id: userId },
      });

    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    if (email && email.toLowerCase().trim() !== user.email) {
      const existing = await strapi.db
        .query("plugin::users-permissions.user")
        .findOne({
          where: { email: email.toLowerCase().trim() },
        });

      if (existing) {
        throw new Error("Email déjà utilisé");
      }
    }

    const updatedUser = await strapi.db
      .query("plugin::users-permissions.user")
      .update({
        where: { id: userId },
        data: {
          username: username || user.username,
          email: email ? email.toLowerCase().trim() : user.email,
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

    let updatedProfile = null;

    if (etudiant) {
      updatedProfile = await strapi.db.query("api::etudiant.etudiant").update({
        where: { id: etudiant.id },
        data: {
          address: address ?? etudiant.address,
          phone: phone ?? etudiant.phone,
        },
        populate: ["user"],
      });
    } else if (owner) {
      updatedProfile = await strapi.db.query("api::owner.owner").update({
        where: { id: owner.id },
        data: {
          address: address ?? owner.address,
          phone: phone ?? owner.phone,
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