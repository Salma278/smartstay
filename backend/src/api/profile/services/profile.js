"use strict";

const fs = require("fs/promises");
const path = require("path");
const crypto = require("crypto");

const ETUDIANT_POPULATE = ["user", "photo", "universityRelation"];
const OWNER_POPULATE = ["user", "main_image"];
const AVATAR_DEBUG_LOG = path.join(strapi.dirs.app.root, "avatar-debug.log");

const appendAvatarDebugLog = async (label, payload) => {
  try {
    const line = `[${new Date().toISOString()}] ${label} ${JSON.stringify(payload)}\n`;
    await fs.appendFile(AVATAR_DEBUG_LOG, line, "utf8");
  } catch (error) {
    strapi.log.error("Erreur ecriture avatar-debug.log", error);
  }
};

const parseJson = (value) => {
  if (value === undefined || value === null) {
    return null;
  }

  if (typeof value === "object") {
    return value;
  }

  if (typeof value !== "string") {
    return null;
  }

  try {
    return JSON.parse(value);
  } catch {
    return null;
  }
};

const normalizeString = (value) => {
  if (value === undefined || value === null) {
    return null;
  }

  const result = String(value).trim();
  return result.length ? result : null;
};

const normalizeDecimal = (value) => {
  if (value === undefined || value === null || value === "") {
    return null;
  }

  const number = Number(value);
  return Number.isFinite(number) ? number : null;
};

const normalizeBoolean = (value) => {
  if (value === undefined || value === null) {
    return null;
  }

  if (typeof value === "boolean") {
    return value;
  }

  const normalized = String(value).trim().toLowerCase();
  if (["true", "1", "yes", "oui"].includes(normalized)) return true;
  if (["false", "0", "no", "non"].includes(normalized)) return false;
  return null;
};

const normalizeEnum = (value, allowed = []) => {
  const raw = normalizeString(value);
  if (!raw) return null;
  const normalized = raw.toLowerCase();
  return allowed.includes(normalized) ? normalized : null;
};

const resolveUniversityId = async (rawUniversityId) => {
  if (rawUniversityId === undefined) return undefined;
  if (rawUniversityId === null || rawUniversityId === "") return null;
  const universityId = Number(rawUniversityId);
  if (Number.isNaN(universityId) || universityId <= 0) {
    throw new Error("universityId invalide");
  }
  const university = await strapi.db.query("api::university.university").findOne({
    where: { id: universityId },
  });
  if (!university) {
    throw new Error("universityId introuvable");
  }
  return universityId;
};

const getAvatarFileFromFiles = (files) => {
  if (!files || typeof files !== "object") {
    return null;
  }

  const candidates = [
    files.avatar,
    files.photo,
    files.photoProfil,
    files["files.avatar"],
    files["files.photo"],
    files["files.photoProfil"],
  ];

  for (const candidate of candidates) {
    if (candidate) {
      return Array.isArray(candidate) ? candidate[0] : candidate;
    }
  }

  const entries = Object.values(files).flatMap((value) =>
    Array.isArray(value) ? value : [value]
  );

  return entries.length ? entries[0] : null;
};

const parsePreferencesValue = (value) => {
  if (value === undefined || value === null) {
    return null;
  }

  if (typeof value === "object") {
    return value;
  }

  return parseJson(value) || null;
};

const mergePreferences = (payload, existingPreferences = null) => {
  const base = existingPreferences && typeof existingPreferences === "object"
    ? { ...existingPreferences }
    : {};

  const fields = {
    preferredLocation: normalizeString(payload.preferredLocation),
    preferredHousingType: normalizeString(payload.preferredHousingType),
    preferredGender: normalizeString(payload.preferredGender),
    budgetMin: normalizeDecimal(payload.budgetMin),
    budgetMax: normalizeDecimal(payload.budgetMax),
    smokingPreference: normalizeBoolean(payload.smokingPreference),
    petsPreference: normalizeBoolean(payload.petsPreference),
    lifestyle: normalizeEnum(payload.lifestyle, ["calme", "sociable", "fetard"]),
    gender: normalizeEnum(payload.genderPreference, ["male", "female", "mixed"]),
    logementType: normalizeEnum(payload.logementType, [
      "studio",
      "appartement",
      "colocation",
      "chambre",
    ]),
    smoker: normalizeBoolean(payload.smokerPreference),
  };

  Object.entries(fields).forEach(([key, value]) => {
    if (value !== null) {
      base[key] = value;
    }
  });

  return Object.keys(base).length ? base : null;
};

const createPublicProfile = (profile, user, profileType) => {
  const university = profile.universityRelation || null;
  const preferences = parsePreferencesValue(profile.preferences);

  return {
    id: profile.id,
    type: profileType,
    user: {
      id: user.id,
      username: user.username,
      user_role: user.user_role,
      email: normalizeString(user.email),
    },
    firstName: normalizeString(profile.nom),
    lastName: normalizeString(profile.prenom),
    fullName:
      [profile.nom, profile.prenom].filter(Boolean).join(" ").trim() || normalizeString(profile.agencyName) || null,
    bio: normalizeString(profile.bio) || normalizeString(profile.description),
    avatar:
      profileType === "student"
        ? profile.photo?.url || null
        : profile.main_image?.url || null,
    gender: normalizeString(profile.gender),
    city: normalizeString(profile.address),
    budget: normalizeDecimal(profile.budget),
    duration: normalizeString(profile.duration),
    cleanliness: normalizeString(profile.cleanliness),
    smoking:
      profile.smoking === true || profile.smoking === false
        ? profile.smoking
        : null,
    pets:
      profile.pets === true || profile.pets === false
        ? profile.pets
        : null,
    preferences: preferences || null,
    preferenceLifestyle: normalizeString(profile.preferenceLifestyle),
    preferenceGender: normalizeString(profile.preferenceGender),
    preferenceLogementType: normalizeString(profile.preferenceLogementType),
    preferenceSmoker:
      profile.preferenceSmoker === true || profile.preferenceSmoker === false
        ? profile.preferenceSmoker
        : null,
    universityId: university?.id ?? null,
    university:
      university == null
        ? normalizeString(profile.university)
        : {
            id: university.id,
            name: university.name,
            city: university.city,
            latitude: university.latitude == null ? null : Number(university.latitude),
            longitude: university.longitude == null ? null : Number(university.longitude),
          },
    universityName: university?.name ?? normalizeString(profile.university),
    faculty: normalizeString(profile.faculty),
    agencyName: normalizeString(profile.agencyName),
    phone: normalizeString(profile.phone),
    address: normalizeString(profile.address),
    verified:
      profile.verified === true || profile.verified === false
        ? profile.verified
        : null,
  };
};

const createPrivateProfile = (publicProfile, profile, user) => {
  return {
    ...publicProfile,
    email: normalizeString(user.email),
    phone: normalizeString(profile.phone),
    address: normalizeString(profile.address),
    rawPreferences: parsePreferencesValue(profile.preferences) || null,
  };
};

const fetchUserById = async (userId) => {
  return await strapi.db.query("plugin::users-permissions.user").findOne({
    where: { id: Number(userId) },
  });
};

const fetchStudentProfileByUserId = async (userId) => {
  return await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { user: Number(userId) },
    populate: ETUDIANT_POPULATE,
  });
};

const fetchOwnerProfileByUserId = async (userId) => {
  return await strapi.db.query("api::owner.owner").findOne({
    where: { user: Number(userId) },
    populate: OWNER_POPULATE,
  });
};

const fetchStudentProfileById = async (profileId) => {
  return await strapi.db.query("api::etudiant.etudiant").findOne({
    where: { id: Number(profileId) },
    populate: ETUDIANT_POPULATE,
  });
};

const fetchOwnerProfileById = async (profileId) => {
  return await strapi.db.query("api::owner.owner").findOne({
    where: { id: Number(profileId) },
    populate: OWNER_POPULATE,
  });
};

const getProfileType = (user) => {
  const role = String(user?.user_role || "").trim().toLowerCase();
  if (role === "student") return "student";
  if (role === "owner") return "owner";
  return null;
};

const buildStudentPayload = (data, existingProfile = null) => {
  const preferences = mergePreferences(data, parsePreferencesValue(existingProfile?.preferences));

  return {
    nom: normalizeString(data.firstName) || normalizeString(data.nom) || existingProfile?.nom || null,
    prenom: normalizeString(data.lastName) || normalizeString(data.prenom) || existingProfile?.prenom || null,
    phone: normalizeString(data.phone) || existingProfile?.phone || null,
    address:
      normalizeString(data.city) || normalizeString(data.address) || existingProfile?.address || null,
    budget:
      normalizeDecimal(data.budget) ??
      normalizeDecimal(data.budgetMax) ??
      normalizeDecimal(data.budgetMin) ??
      existingProfile?.budget ?? null,
    preferences: preferences ? JSON.stringify(preferences) : existingProfile?.preferences || null,
    duration:
      normalizeString(data.durationPreference) ||
      normalizeString(data.duration) ||
      existingProfile?.duration ||
      null,
    gender: normalizeString(data.gender) || existingProfile?.gender || null,
    smoking:
      normalizeBoolean(data.smokingPreference) ??
      normalizeBoolean(data.smoking) ??
      existingProfile?.smoking ??
      null,
    pets:
      normalizeBoolean(data.petsPreference) ??
      normalizeBoolean(data.pets) ??
      existingProfile?.pets ??
      null,
    cleanliness:
      normalizeString(data.cleanlinessLevel) ||
      normalizeString(data.cleanliness) ||
      existingProfile?.cleanliness ||
      null,
    bio: normalizeString(data.bio) || existingProfile?.bio || null,
    university: normalizeString(data.university) || existingProfile?.university || null,
    faculty: normalizeString(data.faculty) || existingProfile?.faculty || null,
    preferenceLifestyle:
      normalizeEnum(data.lifestyle, ["calme", "sociable", "fetard"]) ??
      normalizeEnum(data.preferenceLifestyle, ["calme", "sociable", "fetard"]) ??
      existingProfile?.preferenceLifestyle ??
      null,
    preferenceGender:
      normalizeEnum(data.genderPreference, ["male", "female", "mixed"]) ??
      normalizeEnum(data.preferenceGender, ["male", "female", "mixed"]) ??
      normalizeEnum(data.preferredGender, ["male", "female", "mixed"]) ??
      existingProfile?.preferenceGender ??
      null,
    preferenceLogementType:
      normalizeEnum(data.logementType, ["studio", "appartement", "colocation", "chambre"]) ??
      normalizeEnum(data.preferenceLogementType, ["studio", "appartement", "colocation", "chambre"]) ??
      normalizeEnum(data.preferredLogementType, ["studio", "appartement", "colocation", "chambre"]) ??
      existingProfile?.preferenceLogementType ??
      null,
    preferenceSmoker:
      normalizeBoolean(data.smokerPreference) ??
      normalizeBoolean(data.preferenceSmoker) ??
      normalizeBoolean(data.acceptsSmoker) ??
      existingProfile?.preferenceSmoker ??
      null,
  };
};

const buildOwnerPayload = (data, existingProfile = null) => {
  const preferences = mergePreferences(data, parsePreferencesValue(existingProfile?.preferences));

  return {
    phone: normalizeString(data.phone) || existingProfile?.phone || null,
    address:
      normalizeString(data.city) || normalizeString(data.address) || existingProfile?.address || null,
    agencyName: normalizeString(data.agencyName) || existingProfile?.agencyName || null,
    description:
      normalizeString(data.bio) ||
      normalizeString(data.description) ||
      existingProfile?.description ||
      null,
    preferences: preferences ? JSON.stringify(preferences) : existingProfile?.preferences || null,
    verified: data.verified !== undefined ? !!data.verified : existingProfile?.verified ?? null,
  };
};

const buildProfileResponse = async (profile, profileType) => {
  if (!profile) {
    throw new Error("Profil introuvable");
  }

  const user = await fetchUserById(profile.user?.id || profile.user);
  if (!user) {
    throw new Error("Utilisateur lié au profil introuvable");
  }

  const publicProfile = createPublicProfile(profile, user, profileType);
  const privateProfile = createPrivateProfile(publicProfile, profile, user);

  return {
    profileType,
    publicProfile,
    privateProfile,
  };
};

const extractUploadedFileId = (uploaded) => {
  if (!uploaded) return null;

  if (Array.isArray(uploaded)) {
    return uploaded.length ? uploaded[0]?.id || null : null;
  }

  return uploaded.id || null;
};

const attachMediaToProfile = async ({ fileId, profileId, ref, field }) => {
  if (!fileId || !profileId || !ref || !field) {
    return;
  }

  await strapi.db.connection("files_related_mph")
    .where({
      related_id: Number(profileId),
      related_type: ref,
      field,
    })
    .del();

  await strapi.db.connection("files_related_mph").insert({
    file_id: Number(fileId),
    related_id: Number(profileId),
    related_type: ref,
    field,
    order: 1,
  });
};

const deleteMediaFileById = async (fileId) => {
  if (!fileId) return;

  const existingFile = await strapi.db.connection("files")
    .where({ id: Number(fileId) })
    .first();

  if (existingFile?.url) {
    const localPath = path.join(
      strapi.dirs.app.root,
      "public",
      existingFile.url.replace(/^\/+/, "").replace(/\//g, path.sep)
    );
    await fs.unlink(localPath).catch(() => {});
  }

  await strapi.db.connection("files").where({ id: Number(fileId) }).del();
};

const replaceMediaLinkForProfile = async ({ profileId, ref, field, newFileId }) => {
  const previousLinks = await strapi.db.connection("files_related_mph")
    .where({
      related_id: Number(profileId),
      related_type: ref,
      field,
    })
    .select("file_id");

  await strapi.db.connection("files_related_mph")
    .where({
      related_id: Number(profileId),
      related_type: ref,
      field,
    })
    .del();

  for (const link of previousLinks) {
    if (link?.file_id && Number(link.file_id) !== Number(newFileId)) {
      await deleteMediaFileById(link.file_id).catch(() => {});
    }
  }

  await attachMediaToProfile({
    fileId: newFileId,
    profileId,
    ref,
    field,
  });
};

const createLocalMediaFromBase64 = async ({ buffer, fileName, mimeType }) => {
  const uploadsDir = path.join(strapi.dirs.app.root, "public", "uploads");
  await fs.mkdir(uploadsDir, { recursive: true });

  const safeBaseName = path
    .basename(fileName, path.extname(fileName))
    .replace(/[^a-zA-Z0-9_-]+/g, "_")
    .replace(/^_+|_+$/g, "") || "avatar";
  const ext = path.extname(fileName) || ".png";
  const hash = `${safeBaseName}_${crypto.randomBytes(8).toString("hex")}`;
  const storedFileName = `${hash}${ext}`;
  const storedPath = path.join(uploadsDir, storedFileName);

  await fs.writeFile(storedPath, buffer);
  await appendAvatarDebugLog("createLocalMediaFromBase64.writeFile", {
    storedPath,
    fileName,
    mimeType,
    bytes: buffer.length,
  });

  const now = new Date();
  const fileRecord = {
    document_id: crypto.randomUUID(),
    name: fileName,
    hash,
    ext,
    mime: mimeType,
    size: Number((buffer.length / 1000).toFixed(2)),
    url: `/uploads/${storedFileName}`,
    provider: "local",
    folder_path: "/",
    created_at: now,
    updated_at: now,
    published_at: now,
  };

  const insertResult = await strapi.db.connection("files").insert(fileRecord);
  const fileId = Array.isArray(insertResult)
    ? insertResult[0]
    : insertResult;

  await appendAvatarDebugLog("createLocalMediaFromBase64.insertFile", {
    fileId,
    url: fileRecord.url,
    name: fileRecord.name,
  });

  return { fileId, url: fileRecord.url };
};

const uploadAvatarFile = async (profileType, profileId, files) => {
  const avatarFile = getAvatarFileFromFiles(files);
  if (!avatarFile) {
    throw new Error("Aucune image d'avatar fournie");
  }

  const field = profileType === "student" ? "photo" : "main_image";
  const ref = profileType === "student" ? "api::etudiant.etudiant" : "api::owner.owner";

  const uploaded = await strapi.plugin("upload").service("upload").upload({
    data: {
      refId: profileId,
      ref,
      field,
    },
    files: [avatarFile],
  });

  const fileId = extractUploadedFileId(uploaded);
  await attachMediaToProfile({
    fileId,
    profileId,
    ref,
    field,
  });
};

const uploadAvatarBase64 = async (profileType, profileId, payload) => {
  const imageBase64 = String(payload?.imageBase64 || "").trim();
  const fileName = String(payload?.fileName || "avatar.png").trim() || "avatar.png";
  const mimeType = String(payload?.mimeType || "image/png").trim() || "image/png";

  if (!imageBase64) {
    throw new Error("Image base64 manquante");
  }

  const cleanedBase64 = imageBase64.replace(/^data:[^;]+;base64,/, "");
  const buffer = Buffer.from(cleanedBase64, "base64");

  if (!buffer.length) {
    throw new Error("Image base64 invalide");
  }

  await appendAvatarDebugLog("uploadAvatarBase64.start", {
    profileType,
    profileId,
    fileName,
    mimeType,
    bytes: buffer.length,
  });

  const field = profileType === "student" ? "photo" : "main_image";
  const ref = profileType === "student" ? "api::etudiant.etudiant" : "api::owner.owner";
  const { fileId } = await createLocalMediaFromBase64({
    buffer,
    fileName,
    mimeType,
  });

  await replaceMediaLinkForProfile({
    profileId,
    ref,
    field,
    newFileId: fileId,
  });

  await appendAvatarDebugLog("uploadAvatarBase64.linked", {
    profileId,
    ref,
    field,
    fileId,
  });
};

module.exports = {
  async getMe(userId) {
    const user = await fetchUserById(userId);
    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const student = await fetchStudentProfileByUserId(userId);
    const owner = await fetchOwnerProfileByUserId(userId);
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil introuvable");
    }

    const publicProfile = createPublicProfile(profile, user, profileType);
    const privateProfile = createPrivateProfile(publicProfile, profile, user);

    return {
      profileType,
      publicProfile,
      privateProfile,
    };
  },

  async createProfile(userId, data, files = null) {
    const user = await fetchUserById(userId);
    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const existingStudent = await fetchStudentProfileByUserId(userId);
    const existingOwner = await fetchOwnerProfileByUserId(userId);
    if (existingStudent || existingOwner) {
      throw new Error("Un profil existe déjà pour cet utilisateur");
    }

    const profileType = getProfileType(user);
    if (!profileType) {
      throw new Error("Rôle utilisateur invalide pour la création de profil");
    }

    if (profileType === "student") {
      const payload = buildStudentPayload(data);
      const resolvedUniversityId = await resolveUniversityId(data?.universityId);
      const profile = await strapi.entityService.create("api::etudiant.etudiant", {
        data: {
          ...payload,
          universityRelation: resolvedUniversityId ?? null,
          user: user.id,
        },
        populate: ETUDIANT_POPULATE,
      });

      if (files) {
        await uploadAvatarFile(profileType, profile.id, files);
      }

      return await buildProfileResponse(profile, profileType);
    }

    const payload = buildOwnerPayload(data);
    const profile = await strapi.entityService.create("api::owner.owner", {
      data: {
        ...payload,
        user: user.id,
      },
      populate: OWNER_POPULATE,
    });

    if (files) {
      await uploadAvatarFile(profileType, profile.id, files);
    }

    return await buildProfileResponse(profile, profileType);
  },

  async updateMe(userId, data) {
    const user = await fetchUserById(userId);
    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const student = await fetchStudentProfileByUserId(userId);
    const owner = await fetchOwnerProfileByUserId(userId);
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil introuvable");
    }

    if (profileType === "student") {
      const payload = buildStudentPayload(data, profile);
      const resolvedUniversityId = await resolveUniversityId(data?.universityId);
      const updated = await strapi.entityService.update("api::etudiant.etudiant", profile.id, {
        data: {
          ...payload,
          universityRelation:
            resolvedUniversityId === undefined
              ? profile.universityRelation?.id ?? profile.universityRelation ?? null
              : resolvedUniversityId,
        },
        populate: ETUDIANT_POPULATE,
      });
      return await buildProfileResponse(updated, profileType);
    }

    const payload = buildOwnerPayload(data, profile);
    const updated = await strapi.entityService.update("api::owner.owner", profile.id, {
      data: payload,
      populate: OWNER_POPULATE,
    });
    return await buildProfileResponse(updated, profileType);
  },

  async deleteMe(userId) {
    const student = await fetchStudentProfileByUserId(userId);
    const owner = await fetchOwnerProfileByUserId(userId);
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil introuvable");
    }

    if (profileType === "student") {
      await strapi.entityService.delete("api::etudiant.etudiant", profile.id);
    } else {
      await strapi.entityService.delete("api::owner.owner", profile.id);
    }

    return { deleted: true };
  },

  async updateAvatar(userId, files) {
    if (!files) {
      throw new Error("Aucun fichier fourni pour l'avatar");
    }

    const user = await fetchUserById(userId);
    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const student = await fetchStudentProfileByUserId(userId);
    const owner = await fetchOwnerProfileByUserId(userId);
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil introuvable");
    }

    await uploadAvatarFile(profileType, profile.id, files);

    const updated = profileType === "student"
      ? await fetchStudentProfileById(profile.id)
      : await fetchOwnerProfileById(profile.id);

    return await buildProfileResponse(updated, profileType);
  },

  async updateAvatarFromBase64(userId, payload) {
    await appendAvatarDebugLog("updateAvatarFromBase64.user", {
      userId,
      payloadKeys: Object.keys(payload || {}),
    });

    const user = await fetchUserById(userId);
    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const student = await fetchStudentProfileByUserId(userId);
    const owner = await fetchOwnerProfileByUserId(userId);
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil introuvable");
    }

    await uploadAvatarBase64(profileType, profile.id, payload);

    const updated = profileType === "student"
      ? await fetchStudentProfileById(profile.id)
      : await fetchOwnerProfileById(profile.id);

    return await buildProfileResponse(updated, profileType);
  },

  async deleteAvatar(userId) {
    const user = await fetchUserById(userId);
    if (!user) {
      throw new Error("Utilisateur introuvable");
    }

    const student = await fetchStudentProfileByUserId(userId);
    const owner = await fetchOwnerProfileByUserId(userId);
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil introuvable");
    }

    const field = profileType === "student" ? "photo" : "main_image";
    const updated = await strapi.entityService.update(
      profileType === "student" ? "api::etudiant.etudiant" : "api::owner.owner",
      profile.id,
      {
        data: {
          [field]: null,
        },
        populate: profileType === "student" ? ETUDIANT_POPULATE : OWNER_POPULATE,
      }
    );

    return await buildProfileResponse(updated, profileType);
  },

  async getPreferences(userId) {
    const student = await fetchStudentProfileByUserId(userId);
    const owner = await fetchOwnerProfileByUserId(userId);
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil introuvable");
    }

    if (profileType === "owner") {
      return {
        preferences: null,
        message: "Préférences non disponibles pour le rôle propriétaire",
      };
    }

    return { preferences: parsePreferencesValue(profile.preferences) || {} };
  },

  async updatePreferences(userId, data) {
    const student = await fetchStudentProfileByUserId(userId);
    const owner = await fetchOwnerProfileByUserId(userId);
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil introuvable");
    }

    if (profileType === "owner") {
      throw new Error("Préférences non prises en charge pour les propriétaires");
    }

    const existingPreferences = parsePreferencesValue(profile.preferences);
    const updatedPreferences = mergePreferences(data, existingPreferences);

    const updated = await strapi.entityService.update("api::etudiant.etudiant", profile.id, {
      data: {
        preferences: updatedPreferences ? JSON.stringify(updatedPreferences) : null,
        preferenceLifestyle:
          normalizeEnum(data.lifestyle, ["calme", "sociable", "fetard"]) ??
          normalizeEnum(data.preferenceLifestyle, ["calme", "sociable", "fetard"]) ??
          profile.preferenceLifestyle ??
          null,
        preferenceGender:
          normalizeEnum(data.genderPreference, ["male", "female", "mixed"]) ??
          normalizeEnum(data.preferenceGender, ["male", "female", "mixed"]) ??
          normalizeEnum(data.preferredGender, ["male", "female", "mixed"]) ??
          profile.preferenceGender ??
          null,
        preferenceLogementType:
          normalizeEnum(data.logementType, ["studio", "appartement", "colocation", "chambre"]) ??
          normalizeEnum(data.preferenceLogementType, ["studio", "appartement", "colocation", "chambre"]) ??
          normalizeEnum(data.preferredLogementType, ["studio", "appartement", "colocation", "chambre"]) ??
          profile.preferenceLogementType ??
          null,
        preferenceSmoker:
          normalizeBoolean(data.smokerPreference) ??
          normalizeBoolean(data.preferenceSmoker) ??
          normalizeBoolean(data.acceptsSmoker) ??
          profile.preferenceSmoker ??
          null,
      },
      populate: ETUDIANT_POPULATE,
    });

    return {
      preferences: parsePreferencesValue(updated.preferences) || {},
      structured: {
        lifestyle: updated.preferenceLifestyle || null,
        gender: updated.preferenceGender || null,
        logementType: updated.preferenceLogementType || null,
        smoker:
          updated.preferenceSmoker === true || updated.preferenceSmoker === false
            ? updated.preferenceSmoker
            : null,
      },
    };
  },

  async getPublicProfile(profileId, requestedType = null) {
    const normalizedType = normalizeString(requestedType)?.toLowerCase() || null;
    const student = normalizedType === "owner" ? null : await fetchStudentProfileById(profileId);
    const owner =
      normalizedType === "student"
        ? null
        : !student
          ? await fetchOwnerProfileById(profileId)
          : null;
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil public introuvable");
    }

    const user = await fetchUserById(profile.user?.id || profile.user);
    if (!user) {
      throw new Error("Utilisateur lié au profil introuvable");
    }

    return createPublicProfile(profile, user, profileType);
  },

  async getPublicProfileByUserId(userId, requestedType = null) {
    const normalizedType = normalizeString(requestedType)?.toLowerCase() || null;
    const student =
      normalizedType === "owner" ? null : await fetchStudentProfileByUserId(userId);
    const owner =
      normalizedType === "student"
        ? null
        : !student
          ? await fetchOwnerProfileByUserId(userId)
          : null;
    const profileType = student ? "student" : owner ? "owner" : null;
    const profile = student || owner;

    if (!profile) {
      throw new Error("Profil public introuvable");
    }

    const user = await fetchUserById(profile.user?.id || profile.user);
    if (!user) {
      throw new Error("Utilisateur lié au profil introuvable");
    }

    return createPublicProfile(profile, user, profileType);
  },
};
