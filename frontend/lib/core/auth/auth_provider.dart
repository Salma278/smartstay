import 'dart:async';

import 'package:flutter/material.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';
import 'package:smartstay/model/auth/domain/entities/auth_session.dart';
import 'package:smartstay/views/assistant/assistant_memory_store.dart';
import 'package:smartstay/views/chat/firebase_push_service.dart';

typedef SessionResetCallback = FutureOr<void> Function();

class AuthProvider extends ChangeNotifier {
  AuthProvider({ApiAuthRepository? authRepository})
    : _authRepository = authRepository ?? ApiAuthRepository() {
    _instance = this;
    unawaited(loadSession());
  }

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
  String? get pendingRoute => _pendingRoute;

  void bindNavigator(GlobalKey<NavigatorState> navigatorKey) {
    _navigatorKey = navigatorKey;
  }

  void registerSessionResetCallback(SessionResetCallback callback) {
    _resetCallbacks.add(callback);
  }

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
  }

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
  }

  Future<void> setAuthenticatedSession(AuthSession session) async {
    _applySession(session, sessionExpired: false);
    notifyListeners();
  }

  Future<void> logout({String? message}) async {
    await clearSession();
    await _runSensitiveResets();
    _goToLogin(message: message);
  }

  Future<void> clearSession() async {
    await _authRepository.clearSession();
    _applySession(null, sessionExpired: false);
    notifyListeners();
  }

  Future<void> handleSessionExpired({String? requestedRoute}) async {
    if (_handlingSessionExpiry) {
      return;
    }

    _handlingSessionExpiry = true;
    try {
      if (requestedRoute != null && requestedRoute.trim().isNotEmpty) {
        _pendingRoute = requestedRoute.trim();
      }
      await _authRepository.clearSession();
      _applySession(null, sessionExpired: true);
      await _runSensitiveResets();
      _goToLogin(message: _sessionExpiredMessage);
    } finally {
      _handlingSessionExpiry = false;
      notifyListeners();
    }
  }

  Future<void> redirectToLogin({
    String? requestedRoute,
    String? message,
  }) async {
    if (requestedRoute != null && requestedRoute.trim().isNotEmpty) {
      _pendingRoute = requestedRoute.trim();
    }
    _goToLogin(message: message);
  }

  String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  void clearSessionExpiredFlag() {
    if (!_sessionExpired) {
      return;
    }
    _sessionExpired = false;
    notifyListeners();
  }

  void _applySession(AuthSession? session, {required bool sessionExpired}) {
    _currentUser = session;
    _jwt = session?.token;
    _sessionExpired = sessionExpired;
    if (session != null) {
      _pendingRoute = null;
      _isRedirectingToLogin = false;
    }
  }

  Future<void> _runSensitiveResets() async {
    await FirebasePushService().unregisterCurrentToken();
    await AssistantMemoryStore().clearAll();
    for (final callback in _resetCallbacks) {
      await callback();
    }
  }

  void _goToLogin({String? message}) {
    final context = _navigatorKey?.currentContext;
    final state = _navigatorKey?.currentState;
    if (state == null || context == null) {
      return;
    }

    final now = DateTime.now();
    if (_isRedirectingToLogin) {
      return;
    }
    if (_lastLoginRedirectAt != null &&
        now.difference(_lastLoginRedirectAt!) <
            const Duration(milliseconds: 900)) {
      return;
    }

    final currentRouteName = ModalRoute.of(context)?.settings.name;
    if (message != null && message.trim().isNotEmpty) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.clearSnackBars();
      messenger?.showSnackBar(SnackBar(content: Text(message)));
    }

    if (currentRouteName == '/login') {
      return;
    }

    _isRedirectingToLogin = true;
    _lastLoginRedirectAt = now;
    unawaited(
      state
          .pushNamedAndRemoveUntil('/login', (route) => false)
          .whenComplete(() => _isRedirectingToLogin = false),
    );
  }
}
