//Elle permet de mettre à jour l’UI automatiquement quand l’état change(connexion , deconn,expiration sessin...)
//Elle gère la session de l’utilisateur, le token JWT, et les redirections vers la page de login en cas de besoin
import 'dart:async';

import 'package:smartstay/services/presence_manager.dart';

import 'package:flutter/material.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/services/chat/firebase_push_service.dart';

typedef SessionResetCallback = FutureOr<void> Function();//utilisée pour nettoyer le système

class AuthProvider extends ChangeNotifier {
  AuthProvider({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository() {
    _instance = this;
    unawaited(loadSession());
  }//c’est le composant qui gère la connexion, la session et la sécurité de l’utilisateur(Quand l’application démarre, il essaie de récupérer la session sans bloquer l’écran)
  static AuthProvider? _instance;
  static AuthProvider? get instance => _instance;

  static const _sessionExpiredMessage =
      'Session expirée. Reconnecte-toi pour continuer.';

  final ApiAuthRepository _authRepository;
  final List<SessionResetCallback> _resetCallbacks = [];

  GlobalKey<NavigatorState>? _navigatorKey;
  AuthSession? _currentUser;
  String? _jwt;
  bool _isLoading = false;
  bool _sessionExpired = false;
  bool _handlingSessionExpiry = false;
  bool _isRedirectingToLogin = false;
  DateTime? _lastLoginRedirectAt;
  String? _pendingRoute;

  AuthSession? get currentUser => _currentUser;
  String? get jwt => _jwt;
  bool get isAuthenticated =>
      _currentUser != null && (_jwt?.trim().isNotEmpty ?? false);
  bool get isLoading => _isLoading;
  bool get sessionExpired => _sessionExpired;
  String? get pendingRoute => _pendingRoute;//C’est le cœur qui garde toutes les infos de connexion et contrôle le comportement de l’application

  void bindNavigator(GlobalKey<NavigatorState> navigatorKey) {
    _navigatorKey = navigatorKey;//changer d’écran depuis n’importe où
  }//connecter le système de navigation à AuthProvider

  void registerSessionResetCallback(SessionResetCallback callback) {
    _resetCallbacks.add(callback);
  }//ajouter une fonction à exécuter quand session est supprimée ou déconnecté

  Future<void> loadSession() async {
    _isLoading = true;
    notifyListeners();
    try {
      final session = await _authRepository.restoreSession();
      _applySession(session, sessionExpired: false);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }//récupérer la session utilisateur sauvegardée

  Future<AuthSession?> login({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final session = await _authRepository.signIn(
        email: email,
        password: password,
      );
      _applySession(session, sessionExpired: false);
      return session;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }//connecte l’utilisateur, récupère le token et met à jour l’application

  Future<void> setAuthenticatedSession(AuthSession session) async {
    _applySession(session, sessionExpired: false);
    notifyListeners();
  }//login = authentification classique
//setAuthenticatedSession = connexion déjà prête

  Future<void> logout({String? message}) async {
    try {
      await PresenceManager().dispose();
    } catch (_) {}
    await _authRepository.notifyLogout();
    await clearSession();//Supprimer session
    await _runSensitiveResets();//Nettoyage sécurité
    _goToLogin(message: message);//Redirection ver login
  }

  Future<void> clearSession() async {
    await _authRepository.clearSession();//Supprimer stockage
    _applySession(null, sessionExpired: false);//Reset données
    notifyListeners();//update ui
  }

  Future<void> handleSessionExpired({String? requestedRoute}) async {
    if (_handlingSessionExpiry) {
      return;
    }//Empêcher plusieurs expirations simultanées

    _handlingSessionExpiry = true;
    try {
      if (requestedRoute != null && requestedRoute.trim().isNotEmpty) {
        _pendingRoute = requestedRoute.trim();
      }
      try {
        await PresenceManager().dispose();
      } catch (_) {}
      await _authRepository.clearSession();
      _applySession(null, sessionExpired: true);
      await _runSensitiveResets();
      _goToLogin(message: _sessionExpiredMessage);
    } finally {
      _handlingSessionExpiry = false;
      notifyListeners();
    }
  }//Gérer l’expiration de session, nettoyer et rediriger vers login

  Future<void> redirectToLogin({
    String? requestedRoute,
    String? message,
  }) async {
    if (requestedRoute != null && requestedRoute.trim().isNotEmpty) {
      _pendingRoute = requestedRoute.trim();
    }
    _goToLogin(message: message);
  }//Rediriger vers login avec message et route demandée

  String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }//Consommer la route en attente

  void clearSessionExpiredFlag() {
    if (!_sessionExpired) {
      return;
    }//Si la session n’est pas expirée, ne rien faire
    _sessionExpired = false;
    notifyListeners();
  }//Réinitialiser le drapeau d’expiration de session

  void _applySession(AuthSession? session, {required bool sessionExpired}) {
    _currentUser = session;
    _jwt = session?.token;
    _sessionExpired = sessionExpired;
    if (session != null) {
      _pendingRoute = null;
      _isRedirectingToLogin = false;
    }
  }//Mettre à jour les données de session et les indicateurs d’état

  Future<void> _runSensitiveResets() async {
    await FirebasePushService().unregisterCurrentToken();
    await AssistantMemoryStore().clearAll();
    for (final callback in _resetCallbacks) {
      await callback();
    }
  }//Exécuter les fonctions de nettoyage sensibles, comme la désinscription des notifications push et le nettoyage de la mémoire de l’assistant

  void _goToLogin({String? message}) {
    final context = _navigatorKey?.currentContext;
    final state = _navigatorKey?.currentState;
    if (state == null || context == null) {
      return;
    }//Si le système de navigation n’est pas prêt, ne rien faire

    final now = DateTime.now();
    if (_isRedirectingToLogin) {
      return;
    }//Empêcher les redirections multiples vers login
    if (_lastLoginRedirectAt != null &&
        now.difference(_lastLoginRedirectAt!) <
            const Duration(milliseconds: 900)) {
      return;
    }//Empêcher les redirections trop fréquentes vers login (ex: en cas de boucle d’erreur)

    final currentRouteName = ModalRoute.of(context)?.settings.name;
    if (message != null && message.trim().isNotEmpty) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.clearSnackBars();
      messenger?.showSnackBar(SnackBar(content: Text(message)));
    }//Afficher un message si fourni

    if (currentRouteName == '/login') {
      return;
    }//Si on est déjà sur la page de login, ma taaml shay

    _isRedirectingToLogin = true;//Indiquer qu’on est en train de rediriger vers login
    _lastLoginRedirectAt = now;//Enregistrer le moment de la redirection pour éviter les redirections trop fréquentes
    unawaited(
      state
          .pushNamedAndRemoveUntil('/login', (route) => false)
          .whenComplete(() => _isRedirectingToLogin = false),
    );
  }//Rediriger vers la page de login, avec des protections contre les redirections multiples ou trop fréquentes, et afficher un message si nécessaire
}
