"use strict";

function templateBySeed(seed, templates) {
  if (templates.length === 0) return "";
  return templates[Math.abs(seed) % templates.length];
}

function seedFromText(text) {
  return String(text || "")
    .split("")
    .reduce((acc, char) => acc + char.charCodeAt(0), 0);
}

function generateNaturalResponse(userQuery, results) {
  if (!results || results.length === 0) {
    return "Je n’ai trouvé aucun logement qui respecte strictement tes critères. Essaie d’élargir légèrement ton budget ou la ville.";
  }

  const seed = seedFromText(userQuery);
  const intro = templateBySeed(seed, [
    "J’ai trié les résultats selon tes critères exacts.",
    "Voilà les options qui matchent vraiment ta demande.",
    "J’ai filtré strictement puis classé par score.",
  ]);

  const lines = results.slice(0, 3).map((item, index) => {
    const reasons = (item.relevanceReasons || []).slice(0, 3).join(", ");
    const price = item.rent_monthly ?? item.price ?? item.prix ?? "N/A";
    const city = item.city ?? item.lieu ?? "N/A";
    return `${index + 1}. ${item.title || item.nom || "Logement"} (${price} DT, ${city}) - score ${item.score}/100 - ${reasons}`;
  });

  const outro = templateBySeed(seed + 7, [
    "Si tu veux, je peux aussi comparer les deux meilleurs en détail.",
    "Je peux maintenant te faire une comparaison claire des 2 premiers.",
    "Dis-moi si tu veux un classement encore plus strict (ex: uniquement meublé).",
  ]);

  return [intro, ...lines, outro].join("\n");
}

function generateComparisonResponse(comparison) {
  const { winner, left, right, reasons } = comparison;
  return [
    `Comparaison: ${left.title || left.nom} vs ${right.title || right.nom}`,
    `Gagnant: ${winner.side} (${winner.score}/100)`,
    ...reasons.map((reason, index) => `${index + 1}. ${reason}`),
  ].join("\n");
}

function generateReliabilityResponse(analysis) {
  const reasons = analysis.reasons.length > 0
    ? analysis.reasons.join(", ")
    : "aucun signal faible détecté";
  return `Statut fiabilité: ${analysis.status}. Raisons: ${reasons}.`;
}

module.exports = {
  generateNaturalResponse,
  generateComparisonResponse,
  generateReliabilityResponse,
};

