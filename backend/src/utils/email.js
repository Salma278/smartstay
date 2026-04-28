"use strict";

const nodemailer = require("nodemailer");

const transporter = nodemailer.createTransport({
  host: process.env.SMTP_HOST,
  port: Number(process.env.SMTP_PORT) || 587,
  secure: false,
  auth: {
    user: process.env.SMTP_USER,
    pass: process.env.SMTP_PASS,
  },
});

if (process.env.NODE_ENV !== "test") {
  transporter.verify((error) => {
    if (error) {
      console.log("SMTP ERROR:", error);
    } else {
      console.log("SMTP is ready to send emails");
    }
  });
}

async function sendEmail(to, subject, text, html = null) {
  if (!process.env.SMTP_HOST || !process.env.SMTP_USER || !process.env.SMTP_PASS) {
    throw new Error("SMTP configuration manquante");
  }

  try {
    const info = await transporter.sendMail({
      from: process.env.EMAIL_FROM || process.env.SMTP_USER,
      to,
      subject,
      text,
      html: html || undefined,
    });

    console.log("Email sent:", info.messageId);
    return info;
  } catch (err) {
    console.log("Error sending email:", err.message);
    throw err;
  }
}

const escapeHtml = (value) =>
  String(value ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#039;");

const toTextBlock = (lines = []) =>
  lines
    .map((line) => String(line || "").trim())
    .filter(Boolean)
    .join("\n");

async function sendSmartStayEmail({
  to,
  subject,
  preheader = "",
  badge = "Bienvenue sur SmartStay",
  title = "Bienvenue sur SmartStay",
  greeting = "Bonjour 👋,",
  intro =
    "Votre compte a été créé avec succès sur la plateforme SmartStay. Veuillez choisir une action ci-dessous :",
  highlights = [],
  primaryAction = null,
  secondaryAction = null,
  note = "Ce lien est valable pendant 1 heure.",
  footer = "© 2026 SmartStay - Cultivons l’avenir ensemble",
}) {
  const safeBadge = escapeHtml(badge);
  const safeTitle = escapeHtml(title || subject || "Notification");
  const safeGreeting = escapeHtml(greeting || "Bonjour,");
  const safeIntro = escapeHtml(intro || "");
  const safePreheader = escapeHtml(preheader || intro || "");
  const safeNote = note ? escapeHtml(note) : "";
  const safeFooter = escapeHtml(footer);

  const safeHighlights = Array.isArray(highlights)
    ? highlights
        .map((item) => String(item || "").trim())
        .filter(Boolean)
        .map((item) => escapeHtml(item))
    : [];

  const normalizeAction = (action) => {
    if (!action || typeof action !== "object") return null;
    const label = String(action.label || "").trim();
    const url = String(action.url || "").trim();
    if (!label || !url) return null;
    return {
      label: escapeHtml(label),
      url: escapeHtml(url),
      kind: action.kind === "secondary" ? "secondary" : "primary",
    };
  };

  const ctaPrimary =
    normalizeAction(primaryAction) ||
    (String(process.env.APP_SET_PASSWORD_URL || "").trim()
      ? normalizeAction({
          label: "Définir le mot de passe",
          url: String(process.env.APP_SET_PASSWORD_URL || "").trim(),
          kind: "primary",
        })
      : null);
  const ctaSecondary =
    normalizeAction(secondaryAction) ||
    (String(process.env.APP_DOWNLOAD_URL || "").trim()
      ? normalizeAction({
          label: "Télécharger l’application",
          url: String(process.env.APP_DOWNLOAD_URL || "").trim(),
          kind: "secondary",
        })
      : null);

  const logoUrl = String(process.env.EMAIL_LOGO_URL || "").trim();
  const logoHtml = logoUrl
    ? `<img src="${escapeHtml(logoUrl)}" alt="SmartStay" width="54" height="54" style="display:block;border:0;outline:none;text-decoration:none;" />`
    : `<div style="width:54px;height:54px;border-radius:14px;background:#EAF1FF;color:#2F67E8;display:flex;align-items:center;justify-content:center;font-size:28px;font-weight:800;">⌂</div>`;

  const buttonHtml = (action) => {
    if (!action) return "";
    const isSecondary = action.kind === "secondary";
    const background = isSecondary ? "#FFFFFF" : "#2563EB";
    const color = isSecondary ? "#2563EB" : "#FFFFFF";
    const border = isSecondary ? "1px solid #BFD4FF" : "1px solid #2563EB";
    return `
      <a href="${action.url}" style="
        display:inline-block;
        min-width:220px;
        text-align:center;
        padding:14px 24px;
        border-radius:12px;
        background:${background};
        color:${color};
        text-decoration:none;
        font-weight:700;
        font-size:16px;
        line-height:1.2;
        border:${border};
        box-sizing:border-box;
      ">${action.label}</a>
    `;
  };

  const html = `
  <!doctype html>
  <html lang="fr">
    <head>
      <meta charset="UTF-8" />
      <meta name="viewport" content="width=device-width,initial-scale=1.0" />
      <title>${escapeHtml(subject)}</title>
    </head>
    <body style="margin:0;padding:0;background:#EEF3FA;font-family:'Segoe UI',Arial,sans-serif;color:#0F172A;">
      <div style="display:none;max-height:0;overflow:hidden;opacity:0;">${safePreheader}</div>
      <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#EEF3FA;padding:28px 12px;">
        <tr>
          <td align="center">
            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:700px;background:#FFFFFF;border-radius:22px;overflow:hidden;border:1px solid #E5EAF3;box-shadow:0 10px 28px rgba(15,23,42,.08);">
              <tr>
                <td style="padding:0;">
                  <div style="height:8px;background:linear-gradient(90deg,#2F67E8,#1F6BFF);"></div>
                </td>
              </tr>
              <tr>
                <td style="padding:36px 34px 14px 34px;">
                  <table role="presentation" cellspacing="0" cellpadding="0" align="center">
                    <tr>
                      <td style="padding-right:12px;vertical-align:middle;">${logoHtml}</td>
                      <td style="vertical-align:middle;">
                        <div style="font-size:13px;font-weight:700;color:#2F67E8;line-height:1;margin-bottom:6px;letter-spacing:.2px;">${safeBadge}</div>
                        <div style="font-size:44px;line-height:1.1;font-weight:800;color:#0F172A;">${safeTitle}</div>
                      </td>
                    </tr>
                  </table>
                </td>
              </tr>
              <tr>
                <td style="padding:10px 34px 0 34px;">
                  <p style="margin:0 0 18px;font-size:18px;line-height:1.4;font-weight:600;color:#1E293B;">${safeGreeting}</p>
                  <p style="margin:0;font-size:16px;line-height:1.75;color:#334155;font-weight:400;">${safeIntro}</p>
                </td>
              </tr>
              ${
                safeHighlights.length
                  ? `<tr>
                <td style="padding:22px 34px 0 34px;">
                  <div style="background:#F8FBFF;border:1px solid #DCE8FF;border-radius:14px;padding:14px 16px;">
                    ${safeHighlights
                      .map(
                        (item) =>
                          `<div style="font-size:14px;line-height:1.65;color:#1E293B;margin:4px 0;">• ${item}</div>`
                      )
                      .join("")}
                  </div>
                </td>
              </tr>`
                  : ""
              }
              ${
                ctaPrimary || ctaSecondary
                  ? `<tr>
                <td style="padding:26px 34px 0 34px;">
                  ${buttonHtml(ctaPrimary)}
                  ${ctaPrimary && ctaSecondary ? '<span style="display:inline-block;width:10px;height:10px;"></span>' : ""}
                  ${buttonHtml(ctaSecondary)}
                </td>
              </tr>`
                  : ""
              }
              ${
                safeNote
                  ? `<tr>
                <td style="padding:22px 34px 8px 34px;">
                  <p style="margin:0;font-size:14px;line-height:1.7;color:#475569;">ℹ️ ${safeNote}</p>
                </td>
              </tr>`
                  : ""
              }
              <tr>
                <td style="padding:18px 34px 28px 34px;">
                  <div style="height:1px;background:#E9EEF7;margin:0 0 18px 0;"></div>
                  <p style="margin:0;font-size:13px;line-height:1.5;color:#64748B;text-align:center;">${safeFooter}</p>
                </td>
              </tr>
            </table>
          </td>
        </tr>
      </table>
    </body>
  </html>`;

  const textLines = [
    title || subject,
    "",
    greeting || "Bonjour,",
    intro || "",
    ...safeHighlights.map((item) => `- ${item.replace(/&amp;/g, "&")}`),
    note ? `\n${note}` : "",
    ctaPrimary ? `\nAction: ${ctaPrimary.label} -> ${ctaPrimary.url}` : "",
    ctaSecondary ? `\nAction: ${ctaSecondary.label} -> ${ctaSecondary.url}` : "",
    "",
    footer,
  ];

  return sendEmail(to, subject, toTextBlock(textLines), html);
}

module.exports = { sendEmail, sendSmartStayEmail, escapeHtml };
