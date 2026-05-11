describe("agentIA response sanitizer", () => {
  let sanitizeAssistantResponse;

  beforeEach(() => {
    jest.resetModules();
    global.strapi = {
      db: { query: jest.fn(() => ({ findOne: jest.fn().mockResolvedValue(null) })) },
      service: jest.fn(() => null),
      log: { error: jest.fn(), warn: jest.fn(), info: jest.fn() },
    };
    const svc = require("../src/api/agent-ia/services/agent-ia");
    sanitizeAssistantResponse = svc.__internals.sanitizeAssistantResponse;
  });

  afterEach(() => {
    delete global.strapi;
    jest.resetAllMocks();
  });

  test("replaces korean text with safe fallback", () => {
    const sanitized = sanitizeAssistantResponse("안녕하세요 스마트 기능입니다", "french");
    expect(sanitized).toContain("Je suis spécialisé uniquement");
  });

  test("replaces unrelated content with safe fallback", () => {
    const sanitized = sanitizeAssistantResponse("La recette de pizza est simple et délicieuse.", "french");
    expect(sanitized).toContain("Je suis spécialisé uniquement");
  });

  test("keeps normal logement response unchanged", () => {
    const input = "J’ai compris 👌 Je cherche un logement avec : Parking.";
    const sanitized = sanitizeAssistantResponse(input, "french");
    expect(sanitized).toBe(input);
  });

  test("keeps normal owner/binome message unchanged", () => {
    const input =
      "Bonjour, ena intéressé(e) bel logement mte3ek. Mazel disponible? Tnajem taatini détails 3al loyer, charges w possibilité naamlou visite? Merci.";
    const sanitized = sanitizeAssistantResponse(input, "tunisian_latin");
    expect(sanitized).toBe(input);
  });
});

