import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:smartstay/core/di/injection_container.dart';

class FirebasePushService {
  FirebasePushService();

  final _registerTokenUseCase = InjectionContainer.I.notification.registerTokenUseCase;
  final _unregisterTokenUseCase =
      InjectionContainer.I.notification.unregisterTokenUseCase;

  bool _initialized = false;
  String? _lastToken;

  Future<void> initialize() async {
    if (_initialized) return;
    if (Firebase.apps.isEmpty) return;

    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    final authorized =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
    if (!authorized) {
      return;
    }

    try {
      final token = await messaging.getToken(
        vapidKey: kIsWeb
            ? const String.fromEnvironment('FIREBASE_WEB_PUSH_CERTIFICATE_KEY')
            : null,
      );
      if (token != null && token.trim().isNotEmpty) {
        _lastToken = token.trim();
        await _registerTokenUseCase(_lastToken!);
      }
    } catch (_) {}

    messaging.onTokenRefresh.listen((newToken) async {
      final cleaned = newToken.trim();
      if (cleaned.isEmpty) return;
      _lastToken = cleaned;
      try {
        await _registerTokenUseCase(cleaned);
      } catch (_) {}
    });

    _initialized = true;
  }

  Future<void> unregisterCurrentToken() async {
    final token = _lastToken;
    if (token == null || token.isEmpty) return;
    try {
      await _unregisterTokenUseCase(token);
    } catch (_) {}
  }

  static void bindForegroundSnackbars(GlobalKey<NavigatorState> navKey) {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final ctx = navKey.currentContext;
      if (ctx == null) return;
      if (!ctx.mounted) return;

      final title = message.notification?.title?.trim().isNotEmpty == true
          ? message.notification!.title!.trim()
          : 'Notification';
      final body = message.notification?.body?.trim().isNotEmpty == true
          ? message.notification!.body!.trim()
          : 'Nouveau message';

      ScaffoldMessenger.of(
        ctx,
      ).showSnackBar(SnackBar(content: Text('$title: $body')));
    });
  }
}
