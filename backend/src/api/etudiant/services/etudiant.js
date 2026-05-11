"use strict";

const { sendSmartStayEmail } = require("../../../utils/email");
const {
  validatePasswordOrThrow,
} = require("../../../utils/password-policy");

const ETUDIANT_POPULATE = ["user", "photo", "universityRelation"];
const UNIVERSITY_ENTITY = "api::university.university";

const resolveUniversityId = async (rawUniversityId) => {
  if (rawUniversityId === undefined) return undefined;
  if (rawUniversityId === null || rawUniversityId === "") return null;
  const universityId = Number(rawUniversityId);
  if (Number.isNaN(universityId) || universityId <= 0) {
    throw new Error("universityId invalide");
  }
  const university = await strapi.db.query(UNIVERSITY_ENTITY).findOne({
    where: { id: universityId },
  });
  if (!university) {
    throw new Error("universityId introuvable");
  }
  return universityId;
};

const enrichUniversityFields = (entity) => {
  if (!entity) return entity;
  const university = entity.universityRelation || null;
  return {
    ...entity,
    universityId: university?.id ?? null,
    university:
      university == null
        ? null
        : {
            id: university.id,
            name: university.name,
            city: university.city,
            latitude: university.latitude == null ? null : Number(university.latitude),
            longitude:
              university.longitude == null ? null : Number(university.longitude),
          },
    // Backward compatibility for older clients still reading `university`.
    universityName: university?.name ?? entity.university ?? null,
  };
};

const getPhotoInputFromFiles = (files) => {
  if (!files) return null;

  const directMatch =
    files.photo ||
    files.photoProfil ||
    files.avatar ||
    files.file ||
    files["files.photo"] ||
    files["files.photoProfil"] ||
    files["files.avatar"] ||
    files["files.file"] ||
    files?.files?.photo ||
    files?.files?.photoProfil ||
    files?.files?.avatar ||
    files?.files?.file;

  if (directMatch) {
    return directMatch;
  }

  const visited = new Set();
  const queue = [files];

  while (queue.length) {
    const current = queue.shift();
    if (!current || typeof current !== "object" || visited.has(current)) {
      continue;
    }

    visited.add(current);

    if (
      typeof current.filepath === "string" ||
      typeof current.path === "string" ||
      typeof current.originalFilename === "string" ||
      typeof current.name === "string"
    ) {
      return current;
    }

    if (Array.isArray(current)) {
      queue.push(...current);
      continue;
    }

    queue.push(...Object.values(current));
  }

  return null;
};

const normalizeFiles = (input) => {
  if (!input) return [];
  return Array.isArray(input) ? input : [input];
};

const extractMediaId = (media) => {
  if (!media) return null;

  if (Array.isArray(media)) {
    return media.length ? media[0]?.id || null : null;
  }

  return media.id || null;
};

const safeDeleteUploadFile = async (fileId) => {
  if (!fileId) return;

  try {
    await strapi.plugin("upload").service("upload").remove({ id: fileId });
  } catch (error) {
    strapi.log.error("Erreur suppression ancien fichier étudiant", error);
  }
};

const slugify = (value = "") => {
  return String(value)
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, ".")
    .replace(/^\.+|\.+$/g, "");
};

const buildUniqueUsername = async ({ username, email, nom, prenom }) => {
  const baseFromInput =
    slugify(username) ||
    slugify([prenom, nom].filter(Boolean).join(".")) ||
    slugify(email?.split("@")[0]) ||
    "student";

  let candidate = baseFromInput;
  let counter = 1;

  while (true) {
    const existing = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { username: candidate },
      });

    if (!existing) {
      return candidate;
    }

    candidate = `${baseFromInput}.${counter}`;
    counter += 1;
  }
};

module.exports = {
  async registerEtudiant(data) {
    const {
      username,
      email,
      password,
      nom,
      prenom,
      phone,
      address,
      budget,
      preferences,
      preferredLocation,
      roommatePreference,
      duration,
      gender,
      smoking,
      pets,
      cleanliness,
      bio,
      university,
      faculty,
      universityId,
    } = data || {};

    if (!email || !password) {
      throw new Error("email et password sont obligatoires");
    }

    const normalizedEmail = email.toLowerCase().trim();
    const normalizedPassword = validatePasswordOrThrow(password);
    const resolvedUniversityId = await resolveUniversityId(universityId);

    const existingUserByEmail = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { email: normalizedEmail },
      });

    if (existingUserByEmail) {
      throw new Error("Cet email est déjà utilisé");
    }

    const generatedUsername = await buildUniqueUsername({
      username,
      email: normalizedEmail,
      nom,
      prenom,
    });

    const studentRole = await strapi.db
      .query("plugin::users-permissions.role")
      .findOne({
        where: { type: "authenticated" },
      });

    if (!studentRole) {
      throw new Error("Le rôle 'authenticated' n'existe pas");
    }

    const newUser = await strapi.plugins["users-permissions"].services.user.add({
      username: generatedUsername,
      email: normalizedEmail,
      password: normalizedPassword,
      role: studentRole.id,
      confirmed: true,
      blocked: false,
      user_role: "student",
    });

    try {
      const etudiant = await strapi.entityService.create(
        "api::etudiant.etudiant",
        {
          data: {
            nom: nom || null,
            prenom: prenom || null,
            phone: phone || null,
            address: address || null,
            budget: budget ?? null,
            preferences: preferences || null,
            preferredLocation: preferredLocation || null,
            roommatePreference: roommatePreference || null,
            duration: duration || null,
            gender: gender || null,
            smoking: smoking ?? false,
            pets: pets ?? false,
            cleanliness: cleanliness || null,
            bio: bio || null,
            university: university || null,
            faculty: faculty || null,
            universityRelation: resolvedUniversityId ?? null,
            preferenceLifestyle: data?.preferenceLifestyle || null,
            preferenceGender: data?.preferenceGender || null,
            preferenceLogementType: data?.preferenceLogementType || null,
            preferenceSmoker:
              data?.preferenceSmoker === true || data?.preferenceSmoker === false
                ? data.preferenceSmoker
                : false,
            user: newUser.id,
          },
          populate: ETUDIANT_POPULATE,
        }
      );

      try {
        await sendSmartStayEmail({
          to: newUser.email,
          subject: "Bienvenue sur SmartStay",
          preheader: "Votre compte étudiant est prêt",
          badge: "Onboarding SmartStay",
          title: "Bienvenue dans SmartStay",
          greeting: `Bonjour ${nom || ""} ${prenom || newUser.username || ""},`,
          intro:
            "Votre compte étudiant a été créé avec succès. Vous pouvez maintenant explorer les logements et envoyer vos demandes.",
          highlights: [
            "Profil: Étudiant",
            `Email: ${newUser.email}`,
            "Accès: Application SmartStay",
          ],
          note: "Conseil: complétez votre profil pour améliorer vos chances d'acceptation.",
          footer: "SmartStay • Trouvez votre logement étudiant plus vite",
        });
      } catch (emailError) {
        strapi.log.error("Erreur envoi email étudiant", emailError);
      }

      return {
        user: {
          id: newUser.id,
          username: newUser.username,
          email: newUser.email,
          user_role: newUser.user_role,
        },
        etudiant: enrichUniversityFields(etudiant),
      };
    } catch (err) {
      strapi.log.error("Erreur création profil étudiant", err);

      await strapi.db.query("plugin::users-permissions.user").delete({
        where: { id: newUser.id },
      });

      throw new Error("Erreur lors de la création du profil étudiant");
    }
  },

  async loginEtudiant(data) {
    const { email, password } = data || {};

    if (!email || !password) {
      throw new Error("email et password sont requis");
    }

    const normalizedEmail = email.toLowerCase().trim();

    const user = await strapi.db
      .query("plugin::users-permissions.user")
      .findOne({
        where: { email: normalizedEmail },
        populate: ["role"],
      });

    if (!user) {
      throw new Error("Identifiants invalides");
    }

    const validPassword =
      await strapi.plugins["users-permissions"].services.user.validatePassword(
        password,
        user.password
      );

    if (!validPassword) {
      throw new Error("Identifiants invalides");
    }

    if (user.blocked) {
      throw new Error("Ce compte est bloqué");
    }

    if (user.confirmed === false) {
      throw new Error("Ce compte n'est pas confirmé");
    }

    if (user.user_role !== "student") {
      throw new Error("Accès refusé : ce compte n'est pas un étudiant");
    }

    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: user.id },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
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
    try {
      await strapi.service("api::presence.presence").heartbeat(user.id);
    } catch (error) {
      strapi.log.warn("Synchronisation présence étudiant ignorée", error);
    }

    const jwt = strapi.plugins["users-permissions"].services.jwt.issue({
      id: user.id,
    });

    return {
      jwt,
      user: {
        id: user.id,
        username: user.username,
        email: user.email,
        user_role: user.user_role,
      },
      etudiant,
    };
  },

  async getByUser(userId) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: Number(userId) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      // Créer automatiquement le profil s'il n'existe pas
      strapi.log.warn(`Profil étudiant manquant pour user ${userId}, création automatique`);

      const user = await strapi.db.query("plugin::users-permissions.user").findOne({
        where: { id: Number(userId) },
      });

      if (!user) {
        throw new Error("Utilisateur introuvable");
      }

      const newEtudiant = await strapi.entityService.create(
        "api::etudiant.etudiant",
        {
          data: {
            nom: null,
            prenom: null,
            user: user.id,
          },
          populate: ETUDIANT_POPULATE,
        }
      );

      return enrichUniversityFields(newEtudiant);
    }

    return enrichUniversityFields(etudiant);
  },

  async updateByUser(userId, data) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: Number(userId) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
    }

    const resolvedUniversityId = await resolveUniversityId(data?.universityId);
    const allowedData = {
      nom: data?.nom ?? etudiant.nom,
      prenom: data?.prenom ?? etudiant.prenom,
      phone: data?.phone ?? etudiant.phone,
      address: data?.address ?? etudiant.address,
      budget: data?.budget ?? etudiant.budget,
      preferences: data?.preferences ?? etudiant.preferences,
      preferredLocation: data?.preferredLocation ?? etudiant.preferredLocation,
      roommatePreference:
        data?.roommatePreference ?? etudiant.roommatePreference,
      duration: data?.duration ?? etudiant.duration,
      gender: data?.gender ?? etudiant.gender,
      smoking: data?.smoking ?? etudiant.smoking,
      pets: data?.pets ?? etudiant.pets,
      cleanliness: data?.cleanliness ?? etudiant.cleanliness,
      bio: data?.bio ?? etudiant.bio,
      university: data?.university ?? etudiant.university,
      faculty: data?.faculty ?? etudiant.faculty,
      universityRelation:
        resolvedUniversityId === undefined
          ? etudiant.universityRelation?.id ?? etudiant.universityRelation
          : resolvedUniversityId,
      preferenceLifestyle:
        data?.preferenceLifestyle ?? etudiant.preferenceLifestyle,
      preferenceGender: data?.preferenceGender ?? etudiant.preferenceGender,
      preferenceLogementType:
        data?.preferenceLogementType ?? etudiant.preferenceLogementType,
      preferenceSmoker: data?.preferenceSmoker ?? etudiant.preferenceSmoker,
    };

    const updated = await strapi.entityService.update(
      "api::etudiant.etudiant",
      etudiant.id,
      {
        data: allowedData,
        populate: ETUDIANT_POPULATE,
      }
    );
    return enrichUniversityFields(updated);
  },

  async updateMyPhoto(userId, files = null) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: Number(userId) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
    }

    const photoInput = getPhotoInputFromFiles(files);
    const photoFiles = normalizeFiles(photoInput);
    const avatarFile = photoFiles[0] || null;
    const oldFileId = extractMediaId(etudiant.photo);

    if (!avatarFile) {
      throw new Error("Aucune image envoyée");
    }

    await strapi.plugin("upload").service("upload").upload({
      data: {
        refId: etudiant.id,
        ref: "api::etudiant.etudiant",
        field: "photo",
      },
      files: [avatarFile],
    });

    const updatedEtudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: etudiant.id },
      populate: ETUDIANT_POPULATE,
    });

    const newFileId = extractMediaId(updatedEtudiant.photo);
    if (oldFileId && newFileId && oldFileId !== newFileId) {
      await safeDeleteUploadFile(oldFileId);
    }

    return updatedEtudiant;
  },

  async deleteMyPhoto(userId) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { user: Number(userId) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Profil étudiant introuvable");
    }

    return await strapi.entityService.update(
      "api::etudiant.etudiant",
      etudiant.id,
      {
        data: {
          photo: null,
        },
        populate: ETUDIANT_POPULATE,
      }
    );
  },

  async findAllEtudiants() {
    const list = await strapi.db.query("api::etudiant.etudiant").findMany({
      populate: ETUDIANT_POPULATE,
    });
    return list.map(enrichUniversityFields);
  },

  async findOneEtudiant(id) {
    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: Number(id) },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Étudiant introuvable");
    }

    return enrichUniversityFields(etudiant);
  },

  async createEtudiant(data) {
    if (!data?.user) {
      return await this.registerEtudiant(data);
    }

    const resolvedUniversityId = await resolveUniversityId(data?.universityId);
    const payload = {
      nom: data?.nom || null,
      prenom: data?.prenom || null,
      phone: data?.phone || null,
      address: data?.address || null,
      budget: data?.budget ?? null,
      preferences: data?.preferences || null,
      preferredLocation: data?.preferredLocation || null,
      roommatePreference: data?.roommatePreference || null,
      duration: data?.duration || null,
      gender: data?.gender || null,
      smoking: data?.smoking ?? false,
      pets: data?.pets ?? false,
      cleanliness: data?.cleanliness || null,
      bio: data?.bio || null,
      university: data?.university || null,
      faculty: data?.faculty || null,
      universityRelation: resolvedUniversityId ?? null,
      preferenceLifestyle: data?.preferenceLifestyle || null,
      preferenceGender: data?.preferenceGender || null,
      preferenceLogementType: data?.preferenceLogementType || null,
      preferenceSmoker:
        data?.preferenceSmoker === true || data?.preferenceSmoker === false
          ? data.preferenceSmoker
          : false,
      user: data?.user ?? null,
    };

    const created = await strapi.entityService.create("api::etudiant.etudiant", {
      data: payload,
      populate: ETUDIANT_POPULATE,
    });
    return enrichUniversityFields(created);
  },

  async updateEtudiant(id, data) {
    const etudiantId = Number(id);

    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: etudiantId },
      populate: ETUDIANT_POPULATE,
    });

    if (!etudiant) {
      throw new Error("Étudiant introuvable");
    }

    const resolvedUniversityId = await resolveUniversityId(data?.universityId);
    const allowedData = {
      nom: data?.nom ?? etudiant.nom,
      prenom: data?.prenom ?? etudiant.prenom,
      phone: data?.phone ?? etudiant.phone,
      address: data?.address ?? etudiant.address,
      budget: data?.budget ?? etudiant.budget,
      preferences: data?.preferences ?? etudiant.preferences,
      preferredLocation: data?.preferredLocation ?? etudiant.preferredLocation,
      roommatePreference:
        data?.roommatePreference ?? etudiant.roommatePreference,
      duration: data?.duration ?? etudiant.duration,
      gender: data?.gender ?? etudiant.gender,
      smoking: data?.smoking ?? etudiant.smoking,
      pets: data?.pets ?? etudiant.pets,
      cleanliness: data?.cleanliness ?? etudiant.cleanliness,
      bio: data?.bio ?? etudiant.bio,
      university: data?.university ?? etudiant.university,
      faculty: data?.faculty ?? etudiant.faculty,
      universityRelation:
        resolvedUniversityId === undefined
          ? etudiant.universityRelation?.id ?? etudiant.universityRelation
          : resolvedUniversityId,
      preferenceLifestyle:
        data?.preferenceLifestyle ?? etudiant.preferenceLifestyle,
      preferenceGender: data?.preferenceGender ?? etudiant.preferenceGender,
      preferenceLogementType:
        data?.preferenceLogementType ?? etudiant.preferenceLogementType,
      preferenceSmoker: data?.preferenceSmoker ?? etudiant.preferenceSmoker,
      user: data?.user ?? etudiant.user?.id ?? etudiant.user,
    };

    const updated = await strapi.entityService.update(
      "api::etudiant.etudiant",
      etudiantId,
      {
        data: allowedData,
        populate: ETUDIANT_POPULATE,
      }
    );
    return enrichUniversityFields(updated);
  },

  async deleteEtudiant(id) {
    const etudiantId = Number(id);

    const etudiant = await strapi.db.query("api::etudiant.etudiant").findOne({
      where: { id: etudiantId },
      populate: ["user"],
    });

    if (!etudiant) {
      throw new Error("Étudiant introuvable");
    }

    const deletedEtudiant = await strapi.entityService.delete(
      "api::etudiant.etudiant",
      etudiantId
    );

    if (etudiant.user) {
      await strapi.db.query("plugin::users-permissions.user").delete({
        where: { id: etudiant.user.id || etudiant.user },
      });
    }

    return deletedEtudiant; 
  },
};
