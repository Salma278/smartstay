# 📝 GUIDE DES MODIFICATIONS À TON CODE EXISTANT

## 🎯 Fichiers à Modifier (Adapte à ta structure)

---

## 1️⃣ LOGIN PAGE (frontend)

**Fichier type**: `lib/views/login_page.dart` ou similaire

**Ajouter à la fonction de succès:**

```dart
// Importer en haut
import 'package:smartstay/services/presence_manager.dart';

// Modifier la fonction qui gère le succès de login
Future<void> _handleLoginSuccess(int userId) async {
  try {
    // 1. Initialiser la présence
    await PresenceManager().initialize(userId);
    print('✅ Présence initialisée pour user $userId');
    
    // 2. Naviguer vers home
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/home');
    }
  } catch (e) {
    print('❌ Erreur initialisation présence: $e');
    // Laisser continuer même si erreur (non-bloquant)
  }
}
```

---

## 2️⃣ LOGOUT PAGE (frontend)

**Fichier type**: `lib/views/home_page.dart`, `lib/widgets/app_drawer.dart` ou `lib/services/auth_service.dart`

**Ajouter à la fonction logout:**

```dart
// Importer en haut
import 'package:smartstay/services/presence_manager.dart';

// Modifier la fonction logout
Future<void> handleLogout() async {
  try {
    // 1. Arrêter la présence
    await PresenceManager().dispose();
    print('✅ Présence arrêtée');
    
    // 2. Autres nettoyages (Firebase, etc.)
    // await FirebaseAuth.instance.signOut();
    
    // 3. Naviguer vers login
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/login');
    }
  } catch (e) {
    print('❌ Erreur logout: $e');
  }
}
```

---

## 3️⃣ PAGE LISTE DES CONVERSATIONS

**Fichier type**: `lib/views/conversations_list_page.dart`

**Remplacer l'affichage du statut ancien:**

```dart
// AVANT (ancien code à supprimer)
class ConversationListItem extends StatelessWidget {
  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(conversation.participantName),
      subtitle: Text('Dernier message: ${conversation.lastMessage}'),
      // ❌ Ancien widget ou texte statique ici
    );
  }
}

// APRÈS (nouveau code avec statut réel)
import 'package:smartstay/widgets/user_presence_indicator.dart';

class ConversationListItem extends StatelessWidget {
  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(conversation.participantName),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ✅ Affiche le statut réel en temps réel
          UserPresenceIndicator(
            userId: conversation.participantId,
            textStyle: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text('Dernier message: ${conversation.lastMessage}'),
        ],
      ),
      onTap: () => _openConversation(conversation),
    );
  }
  
  void _openConversation(Conversation conversation) {
    // Navigation...
  }
}
```

---

## 4️⃣ PAGE DE CHAT (Header)

**Fichier type**: `lib/views/chat_screen.dart` ou `lib/views/conversation_detail_page.dart`

**Modifier l'AppBar pour afficher le statut:**

```dart
// AVANT (ancien AppBar)
AppBar(
  title: Text(participantName),
  // ❌ Pas de statut
)

// APRÈS (nouveau AppBar avec statut)
import 'package:smartstay/widgets/user_presence_indicator.dart';

AppBar(
  title: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(participantName),
      // ✅ Affiche le statut en temps réel dans le header
      UserPresenceIndicator(
        userId: participantId,
        dotSize: 8,
        textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white70,
              fontSize: 11,
            ),
      ),
    ],
  ),
  elevation: 0,
)
```

---

## 5️⃣ PAGE PROFIL UTILISATEUR

**Fichier type**: `lib/views/user_profile_page.dart`

**Ajouter le widget de statut:**

```dart
// Dans le build du profil
import 'package:smartstay/widgets/user_presence_indicator.dart';

class UserProfilePage extends StatelessWidget {
  final int userId;
  final String userName;
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Profil')),
      body: Column(
        children: [
          // Avatar, nom, etc.
          CircleAvatar(
            radius: 50,
            backgroundImage: AssetImage('assets/avatar.png'),
          ),
          Text(userName, style: Theme.of(context).textTheme.titleLarge),
          
          // ✅ Affiche le statut en temps réel
          UserPresenceIndicator(
            userId: userId,
            textStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.grey,
                ),
          ),
          
          // Boutons d'action, etc.
        ],
      ),
    );
  }
}
```

---

## 6️⃣ AUTH SERVICE (si tu en as un)

**Fichier type**: `lib/services/auth_service.dart`

**Adapter la gestion de session:**

```dart
import 'package:smartstay/services/presence_manager.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  
  factory AuthService() => _instance;
  AuthService._internal();
  
  // Login
  Future<bool> login(String email, String password) async {
    try {
      // 1. Authentifier
      // var response = await API.login(email, password);
      
      // 2. Récupérer l'ID utilisateur
      // int userId = response['id'];
      
      // 3. Initialiser la présence ✅
      // await PresenceManager().initialize(userId);
      
      return true;
    } catch (e) {
      print('Login error: $e');
      return false;
    }
  }
  
  // Logout
  Future<void> logout() async {
    try {
      // 1. Arrêter la présence ✅
      await PresenceManager().dispose();
      
      // 2. Autres nettoyages
      // await API.logout();
      
    } catch (e) {
      print('Logout error: $e');
    }
  }
}
```

---

## 7️⃣ NOTIFICATION SERVICE (Optionnel)

**Fichier type**: `lib/services/notification_service.dart` ou `lib/services/message_service.dart`

**Synchroniser avec le statut:**

```dart
import 'package:smartstay/services/presence_manager.dart';
import 'package:smartstay/services/presence_service.dart';

class MessageService {
  // Vérifier si le destinataire est en ligne avant d'envoyer
  Future<void> sendMessage(int receiverId, String message) async {
    try {
      // 1. Vérifier le statut du destinataire
      final presenceService = PresenceManager().service;
      final presence = await presenceService.getPresence(receiverId);
      
      // 2. Adapter le message selon le statut
      if (presence['isOnline']) {
        print('✅ Utilisateur en ligne - message envoyé immédiatement');
      } else {
        print('⏱️ Utilisateur offline - envoyer notification push');
        // sendPushNotification(receiverId, message);
      }
      
      // 3. Envoyer le message
      // await API.sendMessage(receiverId, message);
      
    } catch (e) {
      print('Send error: $e');
    }
  }
}
```

---

## 📋 CHECKLIST FINALE

### À faire:

- [ ] Copier les fichiers créés dans les bons dossiers
- [ ] Exécuter la migration BD
- [ ] Adapter login_page.dart
- [ ] Adapter logout (home_page ou drawer)
- [ ] Adapter conversations_list_page.dart
- [ ] Adapter chat_screen.dart (AppBar)
- [ ] Adapter user_profile_page.dart (si tu as)
- [ ] Adapter auth_service.dart (si tu en as un)
- [ ] Tester: Flutter analyze → No issues
- [ ] Tester: Backend tourne
- [ ] Tester: Login/Logout avec logs
- [ ] Tester: Widget affiche statuts corrects
- [ ] Tester: Multiple users

### À NE PAS faire:

- ❌ Ne pas supprimer l'ancien code avant de tester
- ❌ Ne pas oublier les imports
- ❌ Ne pas utiliser le widget avant PresenceManager.initialize()
- ❌ Ne pas négliger le cleanup au logout

---

## 🆘 Si Ça Ne Marche Pas

### "Cannot find package" Error

```bash
cd frontend
flutter pub get
flutter clean
flutter pub get
```

### "API 404" Error

Vérifier:
1. Backend tourne: `npm run develop` dans `backend/`
2. URL est correct: `http://localhost:1337/api`
3. Fichiers dans `backend/src/api/presence/` existent

### Widget Reste "Loading"

Vérifier:
1. `PresenceManager().initialize(userId)` appelé après login
2. userId est valide (> 0)
3. Backend API répond (tester avec curl)

### Crash App au Login

Ajouter try/catch autour de `PresenceManager().initialize()`:

```dart
try {
  await PresenceManager().initialize(userId);
} catch (e) {
  print('⚠️ Presence init failed, continuing anyway: $e');
}
```

---

**Bon courage! Le système est simple et ultra-fiable une fois intégré.** 🚀
