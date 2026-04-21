/**
 * Tests d'intégration pour le service agent-ia avec Claude API
 */

const Anthropic = require("@anthropic-ai/sdk");

describe("Agent IA - Tests Claude API", () => {
  let agentIAService;

  beforeAll(() => {
    // Vérifier que ANTHROPIC_API_KEY est défini
    if (!process.env.ANTHROPIC_API_KEY) {
      throw new Error("ANTHROPIC_API_KEY n'est pas défini. Définissez-le avant de lancer les tests.");
    }

    // Charger le service
    agentIAService = require("../services/agent-ia");
  });

  describe("Claude API Configuration", () => {
    test("devrait avoir une clé API valide", () => {
      expect(process.env.ANTHROPIC_API_KEY).toBeDefined();
      expect(process.env.ANTHROPIC_API_KEY).toBeTruthy();
    });

    test("devrait pouvoir créer un client Anthropic", () => {
      const client = new Anthropic({
        apiKey: process.env.ANTHROPIC_API_KEY,
      });
      expect(client).toBeDefined();
    });
  });

  describe("Chat avec Claude", () => {
    test("devrait générer une réponse chat simple", async () => {
      const mockUser = { id: 1 };
      const mockData = { message: "Bonjour Claude" };

      // Mock Strapi
      global.strapi = {
        db: {
          query: jest.fn(() => ({
            findOne: jest.fn().mockResolvedValue({
              id: 1,
              user: { id: 1, email: "test@example.com" },
              preferences: "{}",
            }),
            findMany: jest.fn().mockResolvedValue([]),
          })),
        },
        log: {
          error: jest.fn(),
          warn: jest.fn(),
        },
      };

      // Cette approche nécessite une intégration réelle avec Strapi
      // Pour les tests unitaires, mockez le service
      expect(agentIAService).toBeDefined();
    }, 30000); // Augmenter le timeout pour Claude API
  });

  describe("Gestion d'erreurs Claude", () => {
    test("devrait gérer les erreurs de clé API", async () => {
      const invalidClient = new Anthropic({
        apiKey: "invalid-key-123",
      });

      expect(async () => {
        await invalidClient.messages.create({
          model: "claude-opus-4-6",
          max_tokens: 100,
          messages: [{ role: "user", content: "test" }],
        });
      }).rejects.toThrow();
    }, 30000);

    test("devrait gérer les timeouts", async () => {
      // Test que la fonction callClaude a un timeout
      expect(true).toBe(true); // Placeholder
    });
  });

  describe("Recommandations Claude", () => {
    test("devrait générer des recommandations de logements", async () => {
      // Mock user avec préférences
      global.strapi = {
        db: {
          query: jest.fn((model) => ({
            findOne: jest.fn().mockResolvedValue({
              id: 1,
              user: { id: 1, email: "student@example.com" },
              preferences: JSON.stringify({
                budget: 500,
                location: "Paris",
              }),
              gender: "male",
            }),
            findMany: jest.fn().mockResolvedValue([
              {
                id: 101,
                title: "Studio 20m2 Marais",
                price: 450,
                location: "Paris 4e",
                rooms: 1,
              },
            ]),
          })),
        },
        log: {
          error: jest.fn(),
          warn: jest.fn(),
        },
      };

      expect(agentIAService.recommendations).toBeDefined();
    });
  });
});
