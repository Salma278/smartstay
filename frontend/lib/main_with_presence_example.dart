import 'package:flutter/material.dart';
import 'package:smartstay/services/presence_manager.dart';

// TODO: Adapter selon ta structure réelle

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialiser Firebase, etc.
  // await Firebase.initializeApp();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartStay',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isAuthenticated = false;
  int? _currentUserId;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    // Vérifier si l'utilisateur est connecté
    // TODO: Adapter selon ta logique d'auth (Firebase, JWT, etc.)

    // Exemple avec Firebase:
    // final user = FirebaseAuth.instance.currentUser;
    // if (user != null) {
    //   setState(() {
    //     _isAuthenticated = true;
    //     _currentUserId = int.parse(user.uid);
    //   });
    //   await _initializePresence(_currentUserId!);
    // }
  }

  Future<void> _initializePresence(int userId) async {
    try {
      await PresenceManager().initialize(userId);
      // Présence initialisée avec succès
    } catch (e) {
      // Erreur d'initialisation de la présence
    }
  }

  Future<void> _logout() async {
    try {
      // Arrêter la présence
      await PresenceManager().dispose();

      // TODO: Adapter selon ta logique de logout
      // await FirebaseAuth.instance.signOut();

      if (mounted) {
        setState(() {
          _isAuthenticated = false;
          _currentUserId = null;
        });
      }
    } catch (e) {
      // Erreur de déconnexion
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAuthenticated) {
      return LoginPage(onLoginSuccess: (userId) async {
        setState(() {
          _isAuthenticated = true;
          _currentUserId = userId;
        });
        await _initializePresence(userId);
      });
    }

    return HomePage(
      currentUserId: _currentUserId!,
      onLogout: _logout,
    );
  }

  @override
  void dispose() {
    // Nettoyer au dispose
    PresenceManager().dispose();
    super.dispose();
  }
}

// ============================================
// EXEMPLE: LoginPage
// ============================================
class LoginPage extends StatefulWidget {
  final Function(int) onLoginSuccess;

  const LoginPage({
    super.key,
    required this.onLoginSuccess,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  Future<void> _handleLogin() async {
    // TODO: Implémenter la logique de login réelle
    // Pour le test, on utilise un ID arbitraire
    widget.onLoginSuccess(1); // ID utilisateur à adapter
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SmartStay Login')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _handleLogin,
              child: const Text('Login'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}

// ============================================
// EXEMPLE: HomePage avec Présence
// ============================================
class HomePage extends StatelessWidget {
  final int currentUserId;
  final Function() onLogout;

  const HomePage({
    super.key,
    required this.currentUserId,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SmartStay'),
        actions: [
          PopupMenuButton(
            itemBuilder: (context) => [
              PopupMenuItem(
                onTap: onLogout,
                child: const Text('Logout'),
              ),
            ],
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Connecté en tant qu\'utilisateur: $currentUserId'),
            const SizedBox(height: 20),
            const Text('✅ Système de présence initialisé'),
            const Text('Heartbeat envoyé toutes les 30 secondes'),
          ],
        ),
      ),
    );
  }
}
