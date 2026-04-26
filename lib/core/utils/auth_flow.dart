import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';

class AuthFlow {
  AuthFlow._();

  static bool isSessionExpiredError(Object? error) {
    final message = error?.toString().toLowerCase() ?? '';
    return message.contains('session expir') ||
        message.contains('reconnecte-toi') ||
        message.contains('401') ||
        message.contains('403');
  }

  static Future<void> logoutAndRedirectToLogin(
    BuildContext context, {
    ApiAuthRepository? authRepository,
    String? message,
  }) async {
    final repository = authRepository ?? ApiAuthRepository();
    await repository.clearSession();

    if (!context.mounted) {
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (message != null && message.trim().isNotEmpty) {
      messenger?.showSnackBar(SnackBar(content: Text(message)));
    }

    final loginRoute = kIsWeb ? '/admin/login' : '/login';
    Navigator.pushNamedAndRemoveUntil(context, loginRoute, (route) => false);
  }
}

