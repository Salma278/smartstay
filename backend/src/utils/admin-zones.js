"use strict";

const ZONE_BY_WILAYA = {
  tunis: "nord",
  ariana: "nord",
  "ben arous": "nord",
  manouba: "nord",
  nabeul: "nord",
  bizerte: "nord",
  zaghouan: "nord",
  beja: "nord",
  "béja": "nord",
  jendouba: "nord",
  kef: "nord",
  "le kef": "nord",
  siliana: "nord",

  sousse: "centre",
  monastir: "centre",
  mahdia: "centre",
  kairouan: "centre",
  kasserine: "centre",
  "sidi bouzid": "centre",

  sfax: "sud",
  gabes: "sud",
  "gabès": "sud",
  medenine: "sud",
  "médenine": "sud",
  tataouine: "sud",
  gafsa: "sud",
  tozeur: "sud",
  kebili: "sud",
  "kébili": "sud",
};

const WILAYAS_BY_ZONE = {
  nord: [
    "tunis",
    "ariana",
    "ben arous",
    "manouba",
    "nabeul",
    "bizerte",
    "zaghouan",
    "beja",
    "béja",
    "jendouba",
    "le kef",
    "kef",
    "siliana",
  ],
  centre: ["sousse", "monastir", "mahdia", "kairouan", "kasserine", "sidi bouzid"],
  sud: ["sfax", "gabes", "gabès", "médenine", "medenine", "tataouine", "gafsa", "tozeur", "kébili", "kebili"],
};

const CITY_TO_WILAYA = {
  "la marsa": "tunis",
  "el menzah": "tunis",
  carthage: "tunis",
  "bab souika": "tunis",
  "lac 1": "tunis",
  "lac 2": "tunis",
  raoued: "ariana",
  soukra: "ariana",
  "douar hicher": "manouba",
  "hammam lif": "ben arous",
  rades: "ben arous",
  "hammamet": "nabeul",
  "kelibia": "nabeul",
  "sousse ville": "sousse",
  akouda: "sousse",
  "hammam sousse": "sousse",
  "msaken": "sousse",
  monastir: "monastir",
  "beni hassen": "monastir",
  jammel: "monastir",
  "ksar hellal": "monastir",
  sfax: "sfax",
  "sfax ville": "sfax",
  gabes: "gabes",
  "gabès": "gabes",
  medenine: "medenine",
  "médenine": "medenine",
  tataouine: "tataouine",
  gafsa: "gafsa",
  tozeur: "tozeur",
  kebili: "kebili",
  "kébili": "kebili",
};

const normalizeText = (value) =>
  String(value || "")
    .trim()
    .toLowerCase()
    .replace(/\s+/g, " ");

const normalizeZone = (value) => {
  const zone = normalizeText(value);
  if (zone === "nord" || zone === "centre" || zone === "sud") return zone;
  return null;
};

const deriveZoneFromGeo = ({ wilaya, city, location }) => {
  const normalizedWilaya = normalizeText(wilaya);
  if (normalizedWilaya && ZONE_BY_WILAYA[normalizedWilaya]) {
    return ZONE_BY_WILAYA[normalizedWilaya];
  }

  const normalizedCity = normalizeText(city);
  if (normalizedCity) {
    const cityWilaya = CITY_TO_WILAYA[normalizedCity];
    if (cityWilaya && ZONE_BY_WILAYA[cityWilaya]) {
      return ZONE_BY_WILAYA[cityWilaya];
    }
    if (ZONE_BY_WILAYA[normalizedCity]) {
      return ZONE_BY_WILAYA[normalizedCity];
    }
  }

  const normalizedLocation = normalizeText(location);
  if (normalizedLocation) {
    for (const knownWilaya of Object.keys(ZONE_BY_WILAYA)) {
      if (normalizedLocation.includes(knownWilaya)) {
        return ZONE_BY_WILAYA[knownWilaya];
      }
    }
  }

  return null;
};

module.exports = {
  normalizeZone,
  deriveZoneFromGeo,
  WILAYAS_BY_ZONE,
};
