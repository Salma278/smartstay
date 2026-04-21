# SmartStay AI Backend (Express + MySQL)
[![Backend Express CI](https://github.com/Salma278/SmartStay/actions/workflows/backend-express-ci.yml/badge.svg)](https://github.com/Salma278/SmartStay/actions/workflows/backend-express-ci.yml)

Backend complet pour application mobile Flutter de recherche logement et gestion de colocation, avec agent IA hybride (regles + SQL + LLM).

## 1. Architecture du projet

```text
backend-express/
  .env.example
  package.json
  README.md
  sql/
    001_init_schema.sql
  src/
    app.js                         # bootstrap Express + middlewares globaux
    server.js                      # demarrage serveur + test de connexion MySQL
    config/
      env.js                       # variables d'environnement centralisees
      db.js                        # pool MySQL + helper query()
    middlewares/
      authMiddleware.js            # JWT guard
      validate.js                  # validation Joi pour body/query
      errorHandler.js              # 404 + gestion centralisee erreurs
    utils/
      appError.js                  # erreur metier standardisee
      jwt.js                       # signer/verifier JWT
      logger.js                    # logs structurels
      sanitize.js                  # sanitation XSS input
      scoring.js                   # score pertinence logement + compatibilite coloc
    modules/
      index.js                     # routeur principal /api
      auth/
        auth.routes.js
        auth.controller.js
        auth.service.js
        auth.validation.js
      users/
        users.routes.js
        users.controller.js
        users.service.js
      properties/
        properties.routes.js
        properties.controller.js
        properties.service.js
        properties.validation.js
      roommates/
        roommates.routes.js
        roommates.controller.js
        roommates.service.js
        roommates.validation.js
      messaging/
        messaging.routes.js
        messaging.controller.js
        messaging.service.js
        messaging.validation.js
      ai/
        ai.routes.js
        ai.controller.js
        ai.service.js
        ai.repository.js
        ai.intent.js               # extraction intention + criteres depuis texte
        ai.validation.js
        llm.client.js              # selection provider Gemini/Llama + fallback
        gemini.client.js
        llama.client.js
        prompts/
          system.prompt.js
  tests/
    ai.intent.test.js
    scoring.test.js
```

## 2. Flux de communication Flutter <-> Backend <-> IA

1. Flutter appelle les endpoints REST (`/api/...`) avec JWT.
2. Express applique `helmet`, rate limit, sanitation XSS, validation Joi.
3. Services metier executent des requetes SQL parametrees sur MySQL.
4. Module IA:
   - comprend la requete (`ai.intent.js`)
   - applique filtres SQL + scoring (`scoring.js`)
   - genere une reponse naturelle avec provider LLM (`Gemini` ou `Llama`).
5. Chaque interaction IA est historisee dans `ai_logs` + `search_history`.

## 3. Endpoints REST

### Auth / utilisateur
- `POST /api/auth/register`
- `POST /api/auth/login`
- `GET /api/users/me`

### Logements
- `POST /api/properties`
- `GET /api/properties`
- `GET /api/properties/:id`
- `POST /api/properties/:id/favorite`

### Colocation
- `POST /api/roommates/profile`
- `GET /api/roommates/search`
- `GET /api/roommates/suggestions`

### Messagerie
- `POST /api/messaging/conversations`
- `GET /api/messaging/conversations`
- `GET /api/messaging/conversations/:id/messages`
- `POST /api/messaging/messages`

### IA
- `GET /api/ai/history`
- `POST /api/ai/chat`
- `POST /api/ai/recommend-housing`
- `POST /api/ai/recommend-roommates`
- `POST /api/ai/compare-properties`
- `POST /api/ai/generate-message`
- `POST /api/ai/analyze-listing`

## 4. Requetes/Reponses JSON (exemples)

### 4.1 Register

```http
POST /api/auth/register
Content-Type: application/json

{
  "fullName": "Amira Ben Salah",
  "email": "amira@etu.tn",
  "password": "StrongPass123",
  "phone": "+21612345678",
  "role": "student"
}
```

```json
{
  "success": true,
  "data": {
    "token": "<jwt>",
    "user": {
      "id": 15,
      "fullName": "Amira Ben Salah",
      "email": "amira@etu.tn",
      "role": "student"
    }
  }
}
```

### 4.2 IA recommandation logement

```http
POST /api/ai/recommend-housing
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "query": "Je cherche un studio à moins de 400 dinars près de l'ISI Kef",
  "maxBudget": 400,
  "housingType": "studio",
  "city": "Le Kef",
  "maxDistanceKm": 4,
  "limit": 5
}
```

```json
{
  "success": true,
  "data": {
    "criteriaUsed": {
      "maxBudget": 400,
      "city": "Le Kef",
      "housingType": "studio",
      "availableFrom": null,
      "maxDistanceKm": 4,
      "limit": 5
    },
    "totalCount": 12,
    "recommendations": [
      {
        "id": 31,
        "title": "Studio lumineux",
        "rent_monthly": 380,
        "relevanceScore": 91,
        "relevanceBreakdown": {
          "budget": 100,
          "distance": 95,
          "type": 100,
          "availability": 80
        },
        "whyRecommended": "Recommande car prix compatible avec le budget, proximite interessante de l'universite."
      }
    ],
    "assistantSummary": "..."
  }
}
```

### 4.3 IA recommandation colocataires

```http
POST /api/ai/recommend-roommates
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "query": "Trouve-moi une colocation avec des filles calmes et non fumeuses",
  "city": "Le Kef",
  "preferredGender": "female",
  "smokingPreference": false,
  "cleanlinessLevel": "high",
  "limit": 5
}
```

### 4.4 IA comparaison logements

```http
POST /api/ai/compare-properties
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "propertyIdA": 12,
  "propertyIdB": 25
}
```

### 4.5 IA generation message proprietaire

```http
POST /api/ai/generate-message
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "targetType": "landlord",
  "tone": "formal",
  "context": "Je suis etudiante, budget 400 TND, disponible pour visite cette semaine"
}
```

### 4.6 IA analyse annonce suspecte

```http
POST /api/ai/analyze-listing
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "propertyId": 25
}
```

### 4.7 Historique recommandations IA

```http
GET /api/ai/history?limit=20
Authorization: Bearer <jwt>
```

## 5. Prompt systeme de l'agent IA

Fichier: `src/modules/ai/prompts/system.prompt.js`

Principes:
- repondre en francais
- ne pas inventer
- justifier chaque recommandation
- prioriser budget/disponibilite/proximite/fiabilite
- ton naturel, utile, court

## 6. Logique hybride de recommandation

### 6.1 Logement (score pertinence)
- `budget`: 35%
- `distance universite`: 25%
- `type logement`: 20%
- `disponibilite`: 20%

Resultat: `relevanceScore` + `relevanceBreakdown` + `whyRecommended`.

### 6.2 Colocataire (score compatibilite)
- `budget`: 35%
- `tabac`: 25%
- `proprete`: 20%
- `horaires`: 20%

Resultat: `compatibilityScore` + `compatibilityBreakdown` + justification.

### 6.3 Detection annonce suspecte
Regles metier:
- description trop courte
- prix anormalement bas
- adresse manquante
- score de suspicion interne eleve

## 7. Securite et qualite

- validation Joi (`middlewares/validate.js`)
- sanitation XSS (`utils/sanitize.js`)
- JWT auth (`authMiddleware.js`)
- rate limit (`express-rate-limit`)
- hardening headers (`helmet`)
- erreurs centralisees (`errorHandler.js`)
- logs applicatifs (`utils/logger.js`)
- tests unitaires (`tests/`)

## 8. Integration Flutter

1. Ajouter un service API (Dio conseille).
2. Authentifier et stocker JWT (ex: `flutter_secure_storage`).
3. Envoyer `Authorization: Bearer <token>` sur endpoints prives.
4. Creer `AiApiService` Flutter avec:
   - `chat()`
   - `recommendHousing()`
   - `recommendRoommates()`
   - `compareProperties()`
   - `generateMessage()`
   - `analyzeListing()`
   - `getHistory()`
5. Mapper les champs `relevanceScore`, `compatibilityScore`, `whyRecommended`.
6. Afficher a l'utilisateur:
   - reformulation du besoin
   - suggestions ordonnees
   - justification simple

## 9. Configuration provider IA (Gemini ou Llama)

`.env` supporte:

```env
LLM_PROVIDER=gemini
LLM_ALLOW_FALLBACK=true

GEMINI_API_KEY=...
GEMINI_MODEL=gemini-1.5-pro

LLAMA_API_KEY=...
LLAMA_BASE_URL=https://api.llama.com/compat/v1
LLAMA_MODEL=Llama-4-Maverick-17B-128E-Instruct-FP8
```

`LLM_PROVIDER=llama` active Llama.

## 10. Lancement local

```bash
cd backend-express
npm install
cp .env.example .env
mysql -u root -p < sql/001_init_schema.sql
npm run dev
```

Healthcheck:

```http
GET http://localhost:8080/health
```

## 10.1 Tests

Tests unitaires/API mockes:

```bash
npm run test:unit
```

Tests integration MySQL reels (E2E API):

```bash
# Variables optionnelles:
# TEST_DB_HOST, TEST_DB_PORT, TEST_DB_USER, TEST_DB_PASSWORD, TEST_DB_NAME
npm run test:db
```

Les tests integration:
- creent automatiquement le schema dans `TEST_DB_NAME` (defaut: `smartstay_ai_test`)
- nettoient les tables a chaque test
- couvrent auth, profil, logement, favoris, colocation, messagerie, IA + historique

## 11. Base SQL

Le schema complet est dans:
- `sql/001_init_schema.sql`

Tables incluses:
- `users`
- `student_profiles`
- `landlords`
- `properties`
- `property_images`
- `favorites`
- `roommate_profiles`
- `roommate_matches`
- `conversations`
- `conversation_participants`
- `messages`
- `reviews`
- `ai_logs`
- `search_history`

Relations par cles etrangeres + index inclus.

## 12. Protection de branche recommandee (GitHub)

Configurer une regle de protection pour la branche `main`:
- `Require a pull request before merging`
- `Require approvals`: 1 minimum
- `Require status checks to pass before merging`
- Checks obligatoires:
  - `unit-tests`
  - `integration-db-tests`
- `Require branches to be up to date before merging`
- `Require conversation resolution before merging`
- `Do not allow bypassing the above settings` (pour tous, sauf admins si besoin projet)
