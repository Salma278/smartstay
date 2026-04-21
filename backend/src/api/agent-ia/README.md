# Claude API Integration - SmartStay Backend

## ✅ Setup Complété

Le backend SmartStay est maintenant intégré avec **Claude Opus 4.6** via l'API Anthropic.

### Installation

```bash
npm install @anthropic-ai/sdk
```

### Configuration

Ajouter à votre `.env` :

```env
ANTHROPIC_API_KEY=sk-ant-xxxxxxxxxxxx
```

Obtenir une clé API : https://console.anthropic.com/

---

## 📋 Fonctionnalités

### 1. **Chat Assistant** (`/agent-ia/chat`)
- Réponses conversationnelles intelligentes
- Contexte utilisateur et préférences
- Recommandations basées sur le profil

**Exemple** :
```javascript
POST /agent-ia/chat
{
  "message": "Aide-moi à trouver un studio à Paris"
}
```

### 2. **Recommandations Logements** (`/agent-ia/recommendations`)
- Suggestions basées sur budget et localisation
- Explication des choix
- Filtrage intelligent

### 3. **Matching Colocataires** (`/agent-ia/matching`)
- Troupe de profils compatibles
- Score de compatibilité
- Suggestions basées sur préférences

### 4. **Génération Messages** (`/agent-ia/generateMessage`)
- Messages de premier contact
- Demandes de visite
- Négociation de prix

### 5. **Analyse Avis** (`/agent-ia/analyzeReviews`)
- Résumé des avis logements
- Points forts/faibles
- Recommandations de qualité

### 6. **Suggestions Réservation** (`/agent-ia/suggestReservation`)
- Ajustement des dates
- Calcul des disponibilités
- Optimisation du prix

### 7. **Explication Match** (`/agent-ia/explainMatch`)
- Raisons de compatibilité
- Score détaillé
- Conseils d'approche

---

## 🚀 Utilisation

### Chat Simple
```bash
curl -X POST http://localhost:1337/agent-ia/chat \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"message": "Quels logements corresponds à mon budget?"}'
```

### Avec Streaming (optionnel)
```javascript
const { callClaudeStream } = require('./utils/claude-streaming');

const response = await callClaudeStream(prompt, (chunk) => {
  console.log(chunk); // Affiche chaque chunk en temps réel
});
```

---

## ⚙️ Gestion d'Erreurs

Le système gère automatiquement :

- ✅ **Rate Limiting** - Retry automatique avec backoff exponentiel
- ✅ **Timeouts** - 30s par défaut, configurable
- ✅ **Clés Invalides** - Messages d'erreur clairs
- ✅ **Erreurs Réseau** - Reconnexion automatique

### Codes d'erreur

| Code | Signification |
|------|--------------|
| `INVALID_API_KEY` | Clé API invalide |
| `RATE_LIMITED` | Limite dépassée (retry automatique) |
| `TIMEOUT` | Réponse trop lente |
| `CONNECTION_ERROR` | Erreur réseau |
| `SERVER_ERROR` | Erreur serveur Claude |

---

## 🧪 Tests

```bash
# Lancer les tests d'intégration
npm run integration-jest -- agent-ia-claude

# Avec couverture
npm run integration-jest -- --coverage agent-ia-claude
```

---

## 📊 Modèle Claude

- **Modèle** : `claude-opus-4-6` (le plus capable)
- **Max tokens** : 1024 par réponse
- **Timeout** : 30 secondes
- **Retry** : 2 tentatives maximum

Autres modèles disponibles :
- `claude-sonnet-4-6` (plus rapide, moins cher)
- `claude-haiku-4-5` (ultra-rapide, très cheap)

---

## 💡 Bonnes Pratiques

### 1. Gérer les erreurs
```javascript
try {
  await agentIAService.chat(user, data);
} catch (error) {
  if (error.message.includes("ANTHROPIC_API_KEY")) {
    // Config issue
  } else if (error.message.includes("rate")) {
    // Wait and retry
  }
}
```

### 2. Limiter les coûts
- Utiliser `claude-sonnet-4-6` pour les tâches simples
- Cache les prompts système (même contexte réutilisé)
- Limite les max_tokens si possible

### 3. Personnaliser les instructions
```javascript
const instructions = "Tu es un expert en immobilier étudiant...";
```

---

## 🔗 Ressources

- [Documentation Claude API](https://docs.anthropic.com)
- [Modèles disponibles](https://docs.anthropic.com/en/docs/about/models)
- [Pricing](https://www.anthropic.com/pricing)

---

## 🐛 Troubleshooting

**Q: "ANTHROPIC_API_KEY not defined"**
```bash
# Ajouter à .env
ANTHROPIC_API_KEY=sk-ant-...
```

**Q: "Rate limit exceeded"**
- Normal après ~10k requêtes/min
- Le retry automatique gère ça
- Attendre quelques secondes

**Q: "Timeout after 30s"**
- Claude prend plus de 30s
- Augmenter le timeout dans les options
- Ou utiliser streaming pour feedback en temps réel

---

## 📝 Prochaines Améliorations

- [ ] Streaming SSE pour les réponses longues
- [ ] Cache de contexte pour réduire coûts
- [ ] Métriques de coût par endpoint
- [ ] Dashboard d'analytics
- [ ] Multi-language support
- [ ] Fine-tuning sur données SmartStay

---

## 📞 Support

Pour les problèmes :
1. Vérifier les logs : `strapi.log.error()`
2. Consulter la [documentation Anthropic](https://docs.anthropic.com)
3. Vérifier la clé API est valide

**Créé avec ❤️ pour SmartStay - Avril 2026**
