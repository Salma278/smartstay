# SmartStay Backend

Backend Strapi pour SmartStay, avec un module `agent-ia` qui utilise Claude (Anthropic) pour:

- répondre aux questions de l'assistant via un chatbot conversationnel
- recommander des logements personnalisés basés sur le profil utilisateur
- matching étudiant ↔ logement (budget, localisation, distance, type, équipements, disponibilité)
- matching étudiant ↔ colocataire (budget commun, habitudes de vie, style de vie, fumeur/non-fumeur, niveau de calme)
- génération de score de compatibilité en pourcentage
- suggestions automatiques et classement des résultats
- explication contextuelle des suggestions
- génération automatique de messages de premier contact
- analyse des avis et recommandations de qualité
- mise à jour dynamique du matching selon les préférences utilisateur

## Lancement

1. Copier `backend/.env.example` vers `backend/.env` si besoin.
2. Renseigner la configuration MySQL.
3. Ajouter `GEMINI_API_KEY` pour activer l'assistant IA réel.
4. Lancer le serveur:

```bash
npm run develop
```

Le backend démarre par défaut sur `http://127.0.0.1:1337`.

## Variables IA (Claude API)

Variables requises dans `.env`:

```env
ANTHROPIC_API_KEY=sk-ant-xxxxxxxxxxxx
CLAUDE_MODEL=claude-opus-4-6
CLAUDE_MAX_TOKENS=1024
CLAUDE_TIMEOUT=30000
CLAUDE_MAX_RETRIES=2
```

Optionnelles:
```env
CLAUDE_STREAMING=true          # Activer le streaming SSE
CLAUDE_CACHING=true            # Activer le cache de prompt
```

Sans `ANTHROPIC_API_KEY`, l'API `agent-ia` renverra une erreur. Obtenir une clé: https://console.anthropic.com/

## Endpoints Agent IA

Le frontend Flutter appelle:

```text
POST /api/agent-ia/chat                    # Chat conversationnel
GET  /api/agent-ia/recommendations         # Recommandations logements
GET  /api/agent-ia/matching                # Matching colocataires
POST /api/agent-ia/generate-message        # Génération automatique messages
POST /api/agent-ia/analyze-reviews         # Analyse des avis
POST /api/agent-ia/suggest-reservation     # Suggestions de réservation
POST /api/agent-ia/explain-match           # Explication du matching

🆕 NEW ENDPOINTS:
POST /api/agent-ia/search                  # 🚀 Recherche intelligente (principal)
POST /api/agent-ia/refine-search           # 🔍 Affinage de recherche
```

Exemple recherche intelligente:

```json
POST /api/agent-ia/search
{
  "message": "studio <300 près université disponible maintenant",
  "type": "logement"
}

Response:
{
  "status": 200,
  "message": "Trouvé 8 logements compatibles. Classés par compatibilité.",
  "data": {
    "results": [
      {
        "id": 5,
        "title": "Studio moderne",
        "price": 280,
        "compatibilityScore": 92,
        "explanation": "Studio offering excellent value...",
        "matchReasons": ["Budget ✅", "Distance ✅", "WiFi ✅"],
        ...
      }
    ],
    "totalCount": 8,
    "searchCriteria": {
      "budget": { "max": 300 },
      "type": "studio",
      "location": "université",
      ...
    }
  }
}
```

## Fonctionnalités Agent IA

### 1. **Chatbot Conversationnel** (`/agent-ia/chat`)
Assistance intelligente et personnalisée pour la recherche de logement. Claude analyse le profil utilisateur et fournit des recommandations contextuelles.

### 2. **Recommandations** (`/agent-ia/recommendations`)
Suggestions de logements basées sur budget, localisation, distance des établissements et équipements.

### 3. **Matching Étudiant-Logement** (`/agent-ia/matching`)
Compare le profil de l'étudiant avec les annonces. Génère un score de compatibilité en pourcentage pour chaque logement selon:
- Budget
- Localisation et distance
- Type de logement et équipements
- Disponibilité

### 4. **Matching Étudiant-Colocataire**
Identifie des colocataires compatibles basés sur:
- Budget commun
- Habitudes de vie et style de vie
- Préférences fumeur/non-fumeur
- Niveau de calme et horaires

### 5. **Génération Messages** (`/agent-ia/generateMessage`)
Génère automatiquement des messages de premier contact pour demander une visite ou négocier un prix.

### 6. **Analyse Avis** (`/agent-ia/analyzeReviews`)
Résume et analyse les avis des logements. Identifie les points forts/faibles et recommande la qualité.

### 7. **Suggestion Réservation** (`/agent-ia/suggestReservation`)
Optimise les dates et le prix basés sur disponibilité et tendances du marché.

### 8. **Explication Match** (`/agent-ia/explainMatch`)
Explique pourquoi un logement ou colocataire est compatible. Fournit un score détaillé et conseils d'approche.

## Score de Compatibilité

Chaque suggestion est accompagnée d'un score en pourcentage:
- **90-100%** - Excellent match, hautement recommandé
- **75-89%** - Bon match, considérer
- **50-74%** - Match correct
- **< 50%** - Faible match, explorer d'autres options

Les résultats sont toujours classés du plus au moins compatible.

## Mise à Jour Dynamique

Le matching se met à jour en temps réel quand l'utilisateur modifie ses préférences, budget ou critères. Les suggestions sont personnalisées selon l'historique et les interactions passées.

## Vérification rapide

### Test manuel en app Flutter:
- Se connecter dans l'application Flutter.
- Ouvrir la page Assistant IA.
- Envoyer une question pour tester le chat.
- Consulter les recommandations de logements.
- Vérifier le matching et les scores de compatibilité.

### Test automatisé:
```bash
# Lancer le script de test complet
node backend/scripts/test-agent-ia.js
```

Ce script teste les 10 endpoints clés et génère un rapport. Tous les tests doivent passer pour confirmer le fonctionnement 100%.

### Migration depuis Gemini:
Si vous venez d'une version avec Gemini:
```bash
# Exécuter le script de migration
node backend/scripts/migrate-to-claude.js
```

Cela:
- Sauvegarde votre `.env` existant
- Supprime les variables Gemini
- Ajoute les variables Claude
- Valide les dépendances

## Tests

### Tests d'intégration
```bash
# Test complet Agent IA
npm run integration-jest -- agent-ia-claude

# Avec couverture
npm run integration-jest -- --coverage agent-ia-claude
```

### Tests unitaires
```bash
# Test ciblé du service IA
npx jest --runInBand --runTestsByPath ./tests/agent-ia.service.test.js
```

### Tests fonctionnels
```bash
# Valide tous les endpoints (10 tests)
node backend/scripts/test-agent-ia.js

# Avec détails de debug
NODE_DEBUG=* node backend/scripts/test-agent-ia.js
```

## Documentation

Voir aussi:
- `backend/src/api/agent-ia/README.md` - Documentation détaillée de l'API Claude
- `backend/.env.example` - Exemple de configuration
- `backend/src/api/agent-ia/config/claude-config.js` - Configuration des modèles
