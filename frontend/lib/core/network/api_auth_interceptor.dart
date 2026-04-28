import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/auth/auth_provider.dart';
import 'package:smartstay/model/auth/data/repositories/api_auth_repository.dart';

class ApiAuthInterceptor {
  ApiAuthInterceptor._();

  static const sessionExpiredMessage =
      'Session expirée. Reconnecte-toi pour continuer.';
  static const accessDeniedMessage =
      'Accès refusé. Cette action n’est pas autorisée.';

  static bool isUnauthorized(http.Response response) {
    return response.statusCode == 401;
  }

  static bool isForbidden(http.Response response) {
    return response.statusCode == 403;
  }

  static void throwIfUnauthorized(
    http.Response response, {
    ApiAuthRepository? authRepository,
    String? requestedRoute,
  }) {
    if (isForbidden(response)) {
      throw Exception(accessDeniedMessage);
    }

    if (!isUnauthorized(response)) {
      return;
    }

    if (authRepository != null) {
      unawaited(authRepository.clearSession());
    }
    unawaited(
      AuthProvider.instance?.handleSessionExpired(
            requestedRoute: requestedRoute,
          ) ??
          Future<void>.value(),
    );
    throw Exception(sessionExpiredMessage);
  }

  static Map<String, String> withAuthorization({
    required Map<String, String> headers,
    String? token,
  }) {
    final next = <String, String>{...headers};
    if (token != null && token.trim().isNotEmpty) {
      next['Authorization'] = 'Bearer $token';
    }
    return next;
  }
}
