jest.mock("../src/api/notification/services/notification", () => ({
  createNotification: jest.fn().mockResolvedValue({ id: 999 }),
}));

jest.mock("../src/api/colocation/services/colocation", () => ({
  matchColocation: jest.fn(),
}));
const colocationService = require("../src/api/colocation/services/colocation");

describe("agentIAService smart logement parsing", () => {
  const user = { id: 7 };
  const logementFind = jest.fn();

  beforeEach(() => {
    jest.resetModules();
    logementFind.mockReset();

    global.strapi = {
      db: {
        query: jest.fn((uid) => {
          if (uid === "api::etudiant.etudiant") {
            return {
              findOne: jest.fn().mockResolvedValue({
                id: 10,
                user: { id: 7, username: "student7" },
                budget: 500,
                address: "Tunis",
                preferences: { lifestyle: "calme" },
              }),
            };
          }
          return { findOne: jest.fn().mockResolvedValue(null) };
        }),
      },
      service: jest.fn((uid) => {
        if (uid === "api::logement.logement") {
          return { find: logementFind };
        }
        return null;
      }),
      log: {
        info: jest.fn(),
        warn: jest.fn(),
        error: jest.fn(),
      },
    };
  });

  afterEach(() => {
    jest.resetAllMocks();
    delete global.strapi;
  });

  test('1) "nheb logement fi france budget 500"', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");

    const result = await agentIAService.chat(user, {
      message: "nheb logement fi france budget 500",
    });

    expect(result.intent).toBe("OUT_OF_COUNTRY_LOCATION");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("uniquement les logements en Tunisie");
    expect(result.logements).toEqual([]);
    expect(result.reply).not.toContain("NaN");
  });

  test('2) "studio a jendouba moins de 300dt"', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 1, title: "Studio Jendouba" }], meta: {} });

    const result = await agentIAService.chat(user, {
      message: "studio a jendouba moins de 300dt",
    });

    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Jendouba",
        maxPrice: 300,
        details: "studio",
      })
    );
    expect(result.reply).toContain("logements");
    expect(result.reply).not.toContain("NaN");
  });

  test('3) "appartement pour 2 personnes"', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 2, title: "Appartement" }], meta: {} });

    const result = await agentIAService.chat(user, {
      message: "appartement pour 2 personnes",
    });

    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        details: "appartement",
      })
    );
    const searchParams = logementFind.mock.calls[0][0];
    expect(searchParams.location).toBeUndefined();
    expect(result.reply).toEqual(expect.any(String));
    expect(result.reply).not.toContain("NaN");
  });

  test('4) "studio à paris" -> Tunisia only guardrail', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, {
      message: "studio à paris",
    });

    expect(result.intent).toBe("OUT_OF_COUNTRY_LOCATION");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("Tunisie");
    expect(result.logements).toEqual([]);
  });

  test('5) out-of-scope question "tnajem t3awenni ntayeb?"', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, {
      message: "tnajem t3awenni ntayeb?",
    });

    expect(result.intent).toBe("OUT_OF_SCOPE");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("assistant SmartStay");
    expect(result.reply).toContain("logement étudiant");
  });

  test('6) out-of-scope question "chneya recette pizza?"', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, {
      message: "chneya recette pizza?",
    });

    expect(result.intent).toBe("OUT_OF_SCOPE");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("colocation");
  });

  test('7) "aaslema" -> greeting response only', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "aaslema" });

    expect(result.intent).toBe("GREETING");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("assistant SmartStay");
  });

  test('8) "hello" -> greeting response only', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "hello" });

    expect(result.intent).toBe("GREETING");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("Ahla");
  });

  test('9) "chneya météo" -> out of scope response', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "chneya météo?" });

    expect(result.intent).toBe("OUT_OF_SCOPE");
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('10) "nheb nechri dar" -> unsupported housing purchase', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb nechri dar" });

    expect(result.intent).toBe("UNSUPPORTED_HOUSING");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("L’achat ou la vente immobilière n’est pas disponible");
  });

  test('11) "nheb logement" -> asks city and budget clarification', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb logement" });

    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("في أي ville");
    expect(result.reply).toContain("budget");
  });

  test('12) "nheb logement fi jendouba budget 300" -> valid logement search', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 3, title: "Jendouba 300" }], meta: {} });
    const result = await agentIAService.chat(user, {
      message: "nheb logement fi jendouba budget 300",
    });

    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Jendouba",
        maxPrice: 300,
      })
    );
  });

  test('13) "coloc" -> matching flow still works', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    colocationService.matchColocation.mockResolvedValue({
      matches: [{ user: { id: 2, name: "Ahmed" }, score: 84, reason: "ok" }],
    });

    const result = await agentIAService.chat(user, { message: "coloc" });
    expect(result.intent).toBe("MATCH_COLOCATION");
    expect(Array.isArray(result.matches)).toBe(true);
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('14) "nhebek" -> UNKNOWN', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nhebek" });
    expect(result.intent).toBe("UNKNOWN");
    expect(result.reply).toContain("Je n’ai pas bien compris");
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('15) "ok" -> UNKNOWN (without context)', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "ok" });
    expect(result.intent).toBe("UNKNOWN");
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('16) "hhh" -> UNKNOWN', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "hhh" });
    expect(result.intent).toBe("UNKNOWN");
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('17) "yes" -> UNKNOWN (without context)', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "yes" });
    expect(result.intent).toBe("UNKNOWN");
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('18) "nheb nekri" -> SEARCH_LOGEMENT with city/budget clarification', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb nekri" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toBe("باهي 👌 في أي ville تحب تكري؟ وشنوة budget متاعك؟");
  });

  test('18-bis) "nheb kerya" -> SEARCH_LOGEMENT with city/budget clarification', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb kerya" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toBe("باهي 👌 في أي ville تحب تكري؟ وشنوة budget متاعك؟");
  });

  test('18-ter) "nheb karya" -> SEARCH_LOGEMENT with city/budget clarification', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb karya" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toBe("باهي 👌 في أي ville تحب تكري؟ وشنوة budget متاعك؟");
  });

  test('19) "nheb nekri fi jendouba" -> SEARCH_LOGEMENT city Jendouba', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 4, title: "Jendouba rent" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb nekri fi jendouba" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Jendouba",
      })
    );
  });

  test('20) "nheb nkri fi jendouba budget 300" -> SEARCH_LOGEMENT city + budget', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 5, title: "Jendouba 300 rent" }], meta: {} });
    const result = await agentIAService.chat(user, {
      message: "nheb nkri fi jendouba budget 300",
    });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Jendouba",
        maxPrice: 300,
      })
    );
  });

  test('20-bis) "nheb kraya fi jendouba" -> SEARCH_LOGEMENT city Jendouba', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 15, title: "Kraya Jendouba" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb kraya fi jendouba" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Jendouba",
      })
    );
  });

  test('20-quater) "nheb karya fi jendouba" -> SEARCH_LOGEMENT city Jendouba', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 16, title: "Karya Jendouba" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb karya fi jendouba" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Jendouba",
      })
    );
  });

  test('20-quinquies) "nheb karya fi kef budget 300" -> SEARCH_LOGEMENT city Kef + budget', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 17, title: "Karya Kef 300" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb karya fi kef budget 300" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledTimes(1);
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Kef",
        maxPrice: 300,
      })
    );
  });

  test('20-ter) "nheb kerya budget 300" -> SEARCH_LOGEMENT asks for city', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb kerya budget 300" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toContain("ville");
  });

  test('21) "chbik" -> UNKNOWN', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "chbik" });
    expect(result.intent).toBe("UNKNOWN");
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('22) "nheb ntayeb" -> OUT_OF_SCOPE', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb ntayeb" });
    expect(result.intent).toBe("OUT_OF_SCOPE");
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('23) "nheb binome" -> MATCH_COLOCATION', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    colocationService.matchColocation.mockResolvedValue({
      matches: [{ user: { id: 9, name: "Sarra" }, score: 78, reason: "ok" }],
    });
    const result = await agentIAService.chat(user, { message: "nheb binome" });
    expect(result.intent).toBe("MATCH_COLOCATION");
    expect(Array.isArray(result.matches)).toBe(true);
    expect(logementFind).not.toHaveBeenCalled();
  });

  test('24) "nlawej binome" -> MATCH_COLOCATION', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    colocationService.matchColocation.mockResolvedValue({
      matches: [{ user: { id: 8, name: "Ahmed" }, score: 82, reason: "ok" }],
    });
    const result = await agentIAService.chat(user, { message: "nlawej binome" });
    expect(result.intent).toBe("MATCH_COLOCATION");
    expect(Array.isArray(result.matches)).toBe(true);
  });

  test('25) "nheb nal9a binome" -> MATCH_COLOCATION', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    colocationService.matchColocation.mockResolvedValue({
      matches: [{ user: { id: 6, name: "Yassine" }, score: 74, reason: "ok" }],
    });
    const result = await agentIAService.chat(user, { message: "nheb nal9a binome" });
    expect(result.intent).toBe("MATCH_COLOCATION");
    expect(Array.isArray(result.matches)).toBe(true);
  });

  test('26) "chambre proche université avec wifi" -> SEARCH_LOGEMENT with smart amenities', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 6, title: "Chambre Wifi" }], meta: {} });
    const result = await agentIAService.chat(user, {
      message: "chambre proche université avec wifi",
    });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        details: "chambre",
        wifi: "true",
        nearUniversity: "true",
      })
    );
  });

  test('27) "logement moins cher fi kef" -> SEARCH_LOGEMENT with sort price asc', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 7, title: "Kef cheap" }], meta: {} });
    const result = await agentIAService.chat(user, {
      message: "logement moins cher fi kef",
    });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Kef",
        sortBy: "price_asc",
      })
    );
  });

  test('28) "nheb bit f jendouba" -> SEARCH_LOGEMENT, city Jendouba, type chambre', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 8, title: "Bit Jendouba" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb bit f jendouba" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Jendouba",
        details: "chambre",
      })
    );
  });

  test('29) "nheb dar" -> SEARCH_LOGEMENT vague asks city and budget', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb dar" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toBe("وضحلي أكثر 👌 في أي ville تحب logement؟ وشنوة budget متاعك؟");
  });

  test('29-bis) "nheb logement" -> exact vague logement clarification', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb logement" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toBe("وضحلي أكثر 👌 في أي ville تحب logement؟ وشنوة budget متاعك؟");
  });

  test('29-ter) "nheb bit" -> exact vague logement clarification', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb bit" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toBe("وضحلي أكثر 👌 في أي ville تحب logement؟ وشنوة budget متاعك؟");
  });

  test('30) "nheb dar fi kef budget 400" -> SEARCH_LOGEMENT city Kef maxPrice 400', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 9, title: "Dar Kef 400" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb dar fi kef budget 400" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Kef",
        maxPrice: 400,
      })
    );
  });

  test('31) "nheb sokna fi tunis" -> SEARCH_LOGEMENT city Tunis', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 10, title: "Sokna Tunis" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb sokna fi tunis" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Tunis",
      })
    );
  });

  test('32) "nheb kerya fi sfax" -> SEARCH_LOGEMENT city Sfax', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 11, title: "Kerya Sfax" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb kerya fi sfax" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Sfax",
      })
    );
  });

  test('33) "nheb dar b parking w clim fi jendouba" -> amenities + city', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 20, title: "Dar Jendouba" }], meta: {} });
    const result = await agentIAService.chat(user, {
      message: "nheb dar b parking w clim fi jendouba",
    });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        location: "Jendouba",
        amenities: expect.stringContaining("Parking"),
      })
    );
    expect(logementFind.mock.calls[0][0].amenities).toContain("Climatisation");
  });

  test('34) "nheb bit wifi w non fumeur" -> WIFI + Non fumeur', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 21, title: "Bit Wifi" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb bit wifi w non fumeur" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        amenities: expect.stringContaining("WIFI"),
        houseRules: expect.stringContaining("Non fumeur"),
      })
    );
  });

  test('35) "nheb logement meuble cuisine equipee" -> Meuble + Cuisine equipee', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 22, title: "Meuble Cuisine" }], meta: {} });
    const result = await agentIAService.chat(user, {
      message: "nheb logement meuble cuisine equipee",
    });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        amenities: expect.stringContaining("Meuble"),
      })
    );
    expect(logementFind.mock.calls[0][0].amenities).toContain("Cuisine equipee");
  });

  test('36) "nheb studio calme sans animaux" -> Heures calmes + Pas d\'animaux', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    logementFind.mockResolvedValueOnce({ data: [{ id: 23, title: "Studio Calme" }], meta: {} });
    const result = await agentIAService.chat(user, { message: "nheb studio calme sans animaux" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).toHaveBeenCalledWith(
      expect.objectContaining({
        houseRules: expect.stringContaining("Heures calmes"),
      })
    );
    expect(logementFind.mock.calls[0][0].houseRules).toContain("Pas d'animaux");
  });

  test('37) "nheb logement animaux acceptés" -> unsupported pets-allowed clarification', async () => {
    const agentIAService = require("../src/api/agent-ia/services/agent-ia");
    const result = await agentIAService.chat(user, { message: "nheb logement animaux acceptés" });
    expect(result.intent).toBe("SEARCH_LOGEMENT");
    expect(logementFind).not.toHaveBeenCalled();
    expect(result.reply).toBe("Actuellement, je peux filtrer seulement les logements sans animaux.");
  });
});
