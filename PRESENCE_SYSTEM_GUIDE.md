# Guide d'Intégration - Système de Présence En Ligne/Hors Ligne

## 📋 Architecture Complète

### 1. **Base de Données** 
- Table: `user_presence`
- Champs: `user_id`, `is_online`, `last_seen`, `last_activity`
- TTL: 70 secondes pour considérer un utilisateur hors ligne

### 2. **Backend (Node.js/Strapi)**

#### Endpoints API
```
POST   /api/presence/heartbeat      - Marquer comme en ligne
GET    /api/presence/:userId        - Obtenir le statut d'un utilisateur
POST   /api/presence/batch          - Obtenir le statut de plusieurs utilisateurs
POST   /api/presence/offline        - Marquer comme hors ligne
```

#### Service
- `src/api/presence/services/presence.js` - Logique métier
- Gère l'expiration automatique des statuts
- Cache-friendly avec timestamps

### 3. **Frontend (Flutter/Dart)**

#### Services
- `lib/services/presence_service.dart` - Interaction avec l'API
- `lib/services/presence_manager.dart` - Gestionnaire global
- Heartbeat automatique toutes les 30 secondes

#### Widgets
- `lib/widgets/user_presence_indicator.dart` - Affichage du statut

---

## 🚀 Implémentation dans ton Chat

### Étape 1: Initialiser la Présence au Démarrage de l'App

```dart
// Dans main.dart ou au login
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // ... autres initialisations ...
  
  // Récupérer l'ID de l'utilisateur actuel
  final userId = getCurrentUserId(); // À implémenter selon ta logique
  
  // Initialiser le gestionnaire de présence
  await PresenceManager().initialize(userId);
  
  runApp(const MyApp());
}
```

### Étape 2: Utiliser le Widget dans le Chat

#### Exemple 1: Dans la liste des conversations
```dart
class ConversationListItem extends StatelessWidget {
  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(conversation.participantName),
      subtitle: UserPresenceIndicator(
        userId: conversation.participantId,
      ),
      // ...
    );
  }
}
```

#### Exemple 2: Dans l'en-tête de la conversation
```dart
class ChatHeader extends StatelessWidget {
  final int participantId;
  final String participantName;

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(participantName),
          UserPresenceIndicator(
            userId: participantId,
            textStyle: Theme.of(context).textTheme.bodySmall,
            dotSize: 8,
          ),
        ],
      ),
    );
  }
}
```

#### Exemple 3: Dans un profil utilisateur
```dart
class UserProfile extends StatelessWidget {
  final int userId;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        UserAvatar(userId),
        UserPresenceIndicator(
          userId: userId,
          textStyle: Theme.of(context).textTheme.titleMedium,
        ),
        // ...
      ],
    );
  }
}
```

### Étape 3: Nettoyer au Logout

```dart
Future<void> logout() async {
  // Arrêter la synchronisation de présence
  await PresenceManager().dispose();
  
  // ... autres nettoyages ...
  
  // Naviguer vers login
  if (mounted) {
    Navigator.of(context).pushReplacementNamed('/login');
  }
}
```

---

## ⚙️ Configuration Backend

### 1. Créer la Migration BD
```bash
cd backend
# La migration est dans: database/migrations/create_user_presence.sql
# Exécuter manuellement si nécessaire
```

### 2. Démarrer le Backend
```bash
cd backend
npm run develop
# Les endpoints seront disponibles à http://localhost:1337/api
```

---

## 🔧 Paramètres Configurables

### `presence_service.dart` (Frontend)
```dart
static const int heartbeatIntervalSeconds = 30;      // Toutes les 30 secondes
static const int presenceCacheDurationMs = 60000;    // Cache 60 secondes
```

### `presence.js` (Backend)
```javascript
const PRESENCE_ONLINE_TTL_MS = 70 * 1000;  // 70 secondes avant hors ligne
```

---

## 📱 Flux en Temps Réel

### Utilisateur Connecté
1. Au démarrage → `PresenceManager.initialize(userId)` 
2. Heartbeat envoyé immédiatement + toutes les 30s
3. Widget affiche "🟢 En ligne"
4. Au logout → `PresenceManager.dispose()` + `setOffline()`

### Utilisateur Hors Ligne
1. Pas de heartbeat depuis 70 secondes
2. Backend considère hors ligne automatiquement
3. Widget affiche "En ligne il y a X minutes"
4. `lastSeen` mis à jour quand dernier heartbeat reçu

---

## 🧪 Test

### Test Backend
```bash
# Envoyer un heartbeat
curl -X POST http://localhost:1337/api/presence/heartbeat \
  -H "Content-Type: application/json" \
  -d '{"userId": 1}'

# Obtenir le statut
curl http://localhost:1337/api/presence/1

# Obtenir plusieurs statuts
curl -X POST http://localhost:1337/api/presence/batch \
  -H "Content-Type: application/json" \
  -d '{"userIds": [1, 2, 3]}'
```

### Test Frontend
```dart
// Dans une page de test
void main() async {
  // Test du service
  final service = PresenceService();
  
  // Heartbeat
  await service.heartbeat(1);
  
  // Get presence
  final presence = await service.getPresence(1);
  print('Online: ${presence['isOnline']}');
  print('Last Seen: ${presence['lastSeen']}');
}
```

---

## 🐛 Troubleshooting

### Le widget ne se met pas à jour
**Cause**: Le service n'est pas initialisé
**Solution**: Vérifiez que `PresenceManager().initialize()` est appelé

### Les utilisateurs restent "En ligne" indéfiniment
**Cause**: Pas de heartbeat envoyé
**Solution**: Vérifiez le démarrage du gestionnaire et les logs backend

### API retourne 404
**Cause**: Les fichiers ne sont pas au bon endroit
**Solution**: Vérifiez la structure dans `backend/src/api/presence/`

---

## ✅ Checklist d'Implémentation

- [ ] Migration BD exécutée
- [ ] Dossier `backend/src/api/presence/` créé avec tous les fichiers
- [ ] Services Flutter créés dans `frontend/lib/services/`
- [ ] Widget mis à jour
- [ ] `PresenceManager` utilisé dans `main.dart`
- [ ] Widget utilisé dans pages de chat
- [ ] Tests effectués en local
- [ ] Configuration d'URL adaptée pour production

---

## 📊 Points Clés du Système

✅ **100% Réel** - Données en BD, pas de cache côté serveur
✅ **Scalable** - TTL automatique, cleanup des anciennes entrées  
✅ **Efficace** - Heartbeat toutes les 30s, cache client 60s
✅ **Fiable** - Synchronisation backend/frontend
✅ **Multilingue** - Support du français avec `timeago`
