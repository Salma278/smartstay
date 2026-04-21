# Système de Matching - SmartStay Agent IA

## 🎯 Vue d'ensemble

Le système de matching utilise Claude API pour analyser les profils d'étudiants, de logements et de colocataires. Il génère un **score de compatibilité** et propose des suggestions intelligentes et personnalisées.

---

## 1️⃣ Matching Étudiant ↔ Logement

### Critères d'analyse
- **Budget** - Comparaison du budget utilisateur avec le prix du logement
- **Localisation** - Proximité des établissements (université, école, campus)
- **Type de logement** - Studio, T1, T2, chambre, colocation, etc.
- **Distance** - Calcul de la distance de l'établissement
- **Équipements** - Correspondance avec les souhaits de l'utilisateur (wifi, cuisine, parking, etc.)
- **Disponibilité** - Dates d'occupation souhaites vs disponibilité du logement

### Exemple de réponse

```json
{
  "status": 200,
  "data": {
    "candidates": [
      {
        "logementId": 5,
        "titre": "Studio moderne près de l'université",
        "prix": 450,
        "localisation": "Paris 5ème",
        "distance": "0.5 km",
        "compatibiliteScore": 92,
        "raisons": [
          "Budget dans la gamme préférée",
          "Très proche de votre établissement",
          "Dispose du WiFi et de la climatisation",
          "Disponible immédiatement"
        ]
      },
      {
        "logementId": 12,
        "titre": "T1 colocation possible",
        "prix": 520,
        "localisation": "Paris 6ème",
        "distance": "1.2 km",
        "compatibiliteScore": 78,
        "raisons": [
          "Budget acceptable",
          "Localisation proche",
          "Équipements standards"
        ]
      }
    ]
  }
}
```

---

## 2️⃣ Matching Étudiant ↔ Colocataire

### Critères d'analyse
- **Budget commun** - Capacité à partager les frais
- **Habitudes de vie** - Rythme de vie, heures de sommeil
- **Style de vie** - Sorties, loisirs, temps passé à l'extérieur
- **Statut tabagisme** - Fumeur ou non-fumeur
- **Niveau de calme** - Préférence pour le silence ou ambiance sociale
- **Horaires** - Cohérence des horaires (étudiant vs travailleur)
- **Nombre de colocataires souhaité** - Solo, duo, trio, plus

### Exemple de réponse

```json
{
  "status": 200,
  "data": {
    "candidates": [
      {
        "colocataireId": 18,
        "nom": "Alice",
        "age": 21,
        "budget": "450-500€",
        "style": "Calme et studieux",
        "status": "Non-fumeur",
        "compatibiliteScore": 88,
        "raisons": [
          "Budget compatible",
          "Même style de vie calme",
          "Horaires étudiants similaires",
          "Préférence pour environnement paisible"
        ],
        "lieuActuel": "Paris 13ème"
      },
      {
        "colocataireId": 25,
        "nom": "Marc",
        "age": 20,
        "budget": "480€",
        "style": "Sociable, sorties régulières",
        "status": "Non-fumeur",
        "compatibiliteScore": 71,
        "raisons": [
          "Budget acceptable",
          "Horaires compatibles",
          "Styles de vie différents mais complémentaires"
        ],
        "lieuActuel": "Paris 14ème"
      }
    ]
  }
}
```

---

## 📊 Système de Score de Compatibilité

### Interprétation des scores

| Score | Signification | Recommandation |
|-------|---------------|-----------------|
| **90-100%** | Excellent match | ⭐⭐⭐⭐⭐ Fortement recommandé |
| **80-89%** | Très bon match | ⭐⭐⭐⭐ Recommandé |
| **70-79%** | Bon match | ⭐⭐⭐ À considérer |
| **60-69%** | Match acceptable | ⭐⭐ Possible, vérifier détails |
| **50-59%** | Match faible | ⭐ Peu recommandé |
| **< 50%** | Mauvais match | ❌ À éviter |

### Calcul du score

Claude utilise une pondération intelligente:

1. **Critères essentiels** (poids 50%)
   - Budget (30%)
   - Distance/Localisation (20%)

2. **Critères importants** (poids 30%)
   - Équipements/Préférences (15%)
   - Disponibilité (15%)

3. **Critères contextuels** (poids 20%)
   - Habitudes de vie (10%)
   - Style personnel (10%)

---

## 🔄 Mise à Jour Dynamique

### Déclenchement
- Modification du profil utilisateur
- Changement de budget
- Mise à jour des préférences
- Changement d'établissement

### Résultat
Les suggestions se rafraîchissent automatiquement avec:
- Nouveaux scores recalculés
- Reclassement des résultats
- Explications mises à jour
- Recommandations adaptées

### Exemple

```javascript
// Modification du budget
userProfile.budget = 600; // était 450

// Matching automatiquement recalculé
GET /api/agent-ia/matching

// Retourne les logements reclassés avec nouveaux scores
```

---

## 💡 Exemples d'utilisation

### 1. Trouver un logement compatible

```bash
curl -X GET http://localhost:1337/api/agent-ia/matching \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json"
```

### 2. Obtenir une explication de compatibilité

```bash
curl -X POST http://localhost:1337/api/agent-ia/explainMatch \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"logementId": 5}'
```

### 3. Générer un message pour une proposition

```bash
curl -X POST http://localhost:1337/api/agent-ia/generateMessage \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "action": "Demander une visite",
    "logementId": 5
  }'
```

---

## 🎓 Cas d'usage courants

### Scénario 1: Étudiant débutant
- Budget: 450€
- Localisation: Proche université
- Contrainte: Premier logement

**Matching suggère:**
- Logements simples à bon prix
- Proximité maximale
- Colocataires expérimentés pour conseils

### Scénario 2: Changement de domicile
- Budget: 600€ (augmentation)
- Localisation: Plus flexible
- Nouvelles préférences: Plus d'équipements

**Matching suggère:**
- Logements plus grands
- Plus de flexibilité sur distance
- Meilleure qualité/équipements

### Scénario 3: Colocation recherchée
- Budget: 400€ à partager
- Profil: Calme et studieux
- Durée: 12 mois

**Matching suggère:**
- Colocataires avec profil similaire
- Appartements bien situés
- Conditions stables et long terme

---

## ⚙️ Configuration

### Dans `.env`

```env
# Modèles pour matching
CLAUDE_MODEL_MATCHING=claude-opus-4-6
CLAUDE_MAX_TOKENS_MATCHING=2048

# Cache de matching (optionnel)
CLAUDE_CACHING=true
MATCHING_CACHE_TTL=3600  # 1 heure

# Limite de résultats
MATCHING_MAX_RESULTS=10  # Top 10 résultats
```

### Configuration par défaut (claude-config.js)

```javascript
matching: {
  model: CLAUDE_CONFIG.models.smart,
  maxTokens: 2048,
  streaming: true,
  // Poids du scoring
  weights: {
    budget: 0.30,
    location: 0.20,
    equipment: 0.15,
    availability: 0.15,
    lifestyle: 0.10,
    personal: 0.10
  }
}
```

---

## 🔐 Sécurité et Confidentialité

- Les données personnelles sont anonymisées
- Seules les préférences pertinentes sont analysées
- Le matching n'utilise pas de données sensibles
- Conformité RGPD: données supprimées après 30 jours d'inactivité
- Les scores de matching ne sont jamais stockés publiquement

---

## 📈 Métriques

### Suivi disponible
- Score moyen de satisfaction (post-matching)
- Taux de conversion (matching → contact)
- Taux de succès (matching → réservation)
- Temps moyen de réponse
- Qualité des suggestions (retours utilisateur)

### Accès
Via l'endpoint analytics (admin seulement):
```bash
GET /api/agent-ia/analytics/matching
```

---

## 🚀 Prochaines Améliorations

- [ ] Apprentissage du matching basé sur historique
- [ ] Critères de matching personnalisés par établissement
- [ ] Intégration du transport public (temps de trajet)
- [ ] Suggestions de logements émergents
- [ ] Matching multi-établissements (co-working students)
- [ ] API de matching tiers (partager anonymement)
- [ ] Gamification du matching (badges compatibilité)

---

## 📞 Support

Pour les problèmes de matching:
1. Vérifier que le profil utilisateur est complet
2. Consulter les logs: `strapi.log.error()`
3. Vérifier la clé API Claude
4. Lancer les tests: `node backend/scripts/test-agent-ia.js`

**Créé avec ❤️ pour SmartStay - Avril 2026**
