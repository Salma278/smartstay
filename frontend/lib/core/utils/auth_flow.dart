import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smartstay/core/auth/auth_provider.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';

class AuthFlow {
  AuthFlow._();

  static bool isSessionExpiredError(Object? error) {
    final message = error?.toString().toLowerCase() ?? '';
    return message.contains('session expir') ||
        message.contains('reconnecte-toi') ||
        message.contains('401');
  }

  static Future<void> logoutAndRedirectToLogin(
    BuildContext context, {
    ApiAuthRepository? authRepository,
    String? message,
  }) async {
    final provider = context.read<AuthProvider>();
    if (provider.isAuthenticated) {
      await provider.logout(message: message);
      return;
    }
    final repository = authRepository ?? ApiAuthRepository();
    await repository.clearSession();
    if (context.mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    }
  }

  static Future<bool> ensureAuthenticated(
    BuildContext context, {
    required String requestedRoute,
    String message = 'Reconnecte-toi pour continuer.',
  }) async {
    final provider = context.read<AuthProvider>();
    if (!provider.isAuthenticated) {
      await provider.loadSession();
    }
    if (provider.isAuthenticated) {
      return true;
    }
    await provider.redirectToLogin(
      requestedRoute: requestedRoute,
      message: message,
    );
    return false;
  }
}
