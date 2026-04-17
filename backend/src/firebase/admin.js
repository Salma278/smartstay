"use strict";

const fs = require("fs");
const admin = require("firebase-admin");

let firestoreInstance = null;

const getLogger = () => {
  if (global.strapi?.log) {
    return global.strapi.log;
  }

  return {
    info: () => {},
    warn: () => {},
    error: () => {},
  };
};

const buildServiceAccountFromEnv = () => {
  const projectId = process.env.FIREBASE_PROJECT_ID;
  const clientEmail = process.env.FIREBASE_CLIENT_EMAIL;
  const privateKey = process.env.FIREBASE_PRIVATE_KEY;

  if (!projectId || !clientEmail || !privateKey) {
    return null;
  }

  return {
    project_id: projectId,
    client_email: clientEmail,
    private_key: privateKey.replace(/\\n/g, "\n"),
  };
};

const initFirebase = () => {
  if (firestoreInstance) {
    return firestoreInstance;
  }

  const logger = getLogger();

  const serviceAccountPath = process.env.FIREBASE_SERVICE_ACCOUNT_PATH;
  const serviceAccountJson = process.env.FIREBASE_SERVICE_ACCOUNT;
  const projectId = process.env.FIREBASE_PROJECT_ID;

  if (!serviceAccountPath && !serviceAccountJson && !buildServiceAccountFromEnv()) {
    logger.info(
      "Firebase admin non initialisé : FIREBASE_SERVICE_ACCOUNT_PATH ou FIREBASE_SERVICE_ACCOUNT manquant."
    );
    return null;
  }

  let serviceAccount;
  try {
    if (serviceAccountPath) {
      serviceAccount = JSON.parse(fs.readFileSync(serviceAccountPath, "utf8"));
    } else if (serviceAccountJson) {
      serviceAccount = JSON.parse(serviceAccountJson);
    } else {
      serviceAccount = buildServiceAccountFromEnv();
    }
  } catch (error) {
    logger.error("Impossible de charger les informations de compte Firebase", error);
    return null;
  }

  const options = {
    credential: admin.credential.cert(serviceAccount),
  };

  if (projectId) {
    options.projectId = projectId;
  }

  if (!admin.apps.length) {
    admin.initializeApp(options);
  }

  firestoreInstance = admin.firestore();
  return firestoreInstance;
};

const getFirestore = () => initFirebase();

const writeReservation = async (reservationId, payload) => {
  const db = getFirestore();
  if (!db) {
    return null;
  }

  const reservationRef = db.collection("reservations").doc(String(reservationId));
  await reservationRef.set(payload, { merge: true });
  return reservationRef;
};

const writeNotification = async (notificationId, payload) => {
  const db = getFirestore();
  if (!db) {
    return null;
  }

  const notificationRef = db.collection("notifications").doc(String(notificationId));
  await notificationRef.set(payload, { merge: true });
  return notificationRef;
};

module.exports = {
  admin,
  getFirestore,
  writeReservation,
  writeNotification,
};
