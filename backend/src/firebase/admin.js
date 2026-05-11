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

const writeConversation = async (conversationId, payload) => {
  const db = getFirestore();
  if (!db) {
    return null;
  }

  const conversationRef = db.collection("conversations").doc(String(conversationId));
  await conversationRef.set(payload, { merge: true });
  return conversationRef;
};

const writeConversationMessage = async (conversationId, messageId, payload) => {
  const db = getFirestore();
  if (!db) {
    return null;
  }

  const messageRef = db
    .collection("conversations")
    .doc(String(conversationId))
    .collection("messages")
    .doc(String(messageId));
  await messageRef.set(payload, { merge: true });
  return messageRef;
};

const buildAssistantSummaryPayload = (userId, sessionId, payload = {}) => {
  const summary = {
    userId: Number(userId),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  };

  const text = String(payload.text || "").trim();
  if (text) {
    summary.lastMessage = text;
  }

  if (payload.role) {
    summary.lastRole = String(payload.role);
  }

  if (payload.interactionId) {
    summary.lastInteractionId = String(payload.interactionId);
  }

  if (payload.intent) {
    summary.lastIntent = String(payload.intent);
  }

  const messageAt =
    payload.clientTimestamp ||
    payload.strapiCreatedAt ||
    payload.createdAt ||
    null;
  if (messageAt && typeof messageAt !== "object") {
    summary.lastMessageAt = String(messageAt);
  }

  if (sessionId) {
    summary.sessionId = String(sessionId);
  }

  return summary;
};

const writeAssistantMessage = async (userId, sessionId, messageId, payload) => {
  const db = getFirestore();
  if (!db) {
    return null;
  }

  const assistantRootRef = db
    .collection("assistant_conversations")
    .doc(String(userId));
  const sessionRef = assistantRootRef
    .collection("sessions")
    .doc(String(sessionId));
  const messageRef = sessionRef
    .collection("messages")
    .doc(String(messageId));

  const summaryPayload = buildAssistantSummaryPayload(userId, sessionId, payload);
  await assistantRootRef.set(summaryPayload, { merge: true });
  await sessionRef.set(summaryPayload, { merge: true });
  await messageRef.set(payload, { merge: true });
  return messageRef;
};

const deleteConversationMessage = async (conversationId, messageId) => {
  const db = getFirestore();
  if (!db) {
    return null;
  }

  const messageRef = db
    .collection("conversations")
    .doc(String(conversationId))
    .collection("messages")
    .doc(String(messageId));
  await messageRef.delete();
  return messageRef;
};

const sendPushToTokens = async ({ tokens = [], title, body, data = {} }) => {
  if (!Array.isArray(tokens) || !tokens.length) {
    return { successCount: 0, failureCount: 0, invalidTokens: [] };
  }

  const db = getFirestore();
  if (!db) {
    return { successCount: 0, failureCount: tokens.length, invalidTokens: [] };
  }

  const messaging = admin.messaging();
  const response = await messaging.sendEachForMulticast({
    tokens,
    notification: {
      title: String(title || "SmartStay"),
      body: String(body || ""),
    },
    data: Object.keys(data || {}).reduce((acc, key) => {
      acc[key] = String(data[key] ?? "");
      return acc;
    }, {}),
    android: {
      priority: "high",
      notification: { sound: "default" },
    },
    apns: {
      payload: {
        aps: {
          sound: "default",
        },
      },
    },
  });

  const invalidTokens = [];
  response.responses.forEach((item, index) => {
    if (!item.success) {
      const code = item.error?.code || "";
      if (
        code.includes("registration-token-not-registered") ||
        code.includes("invalid-argument")
      ) {
        invalidTokens.push(tokens[index]);
      }
    }
  });

  return {
    successCount: response.successCount,
    failureCount: response.failureCount,
    invalidTokens,
  };
};

module.exports = {
  admin,
  getFirestore,
  writeReservation,
  writeNotification,
  writeConversation,
  writeConversationMessage,
  writeAssistantMessage,
  deleteConversationMessage,
  sendPushToTokens,
};
