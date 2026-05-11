//intercepte les réponses HTTP pour gérer automatiquement les erreurs d’authentification et sécuriser l’application
import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:smartstay/core/auth/auth_provider.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';

class ApiAuthInterceptor {//fournit des méthodes statiques pour gérer l’authentification dans les requêtes API. Elle vérifie les réponses pour détecter les erreurs d’authentification (401 Unauthorized et 403 Forbidden) et agit en conséquence, comme effacer la session et rediriger vers la page de login si nécessaire. Elle offre également une méthode pour ajouter le token d’authentification aux en-têtes des requêtes.
  ApiAuthInterceptor._();

  static const sessionExpiredMessage =
      'Session expirée. Reconnecte-toi pour continuer.';
  static const accessDeniedMessage =
      'Accès refusé. Cette action n’est pas autorisée.';

  static bool isUnauthorized(http.Response response) {//
    return response.statusCode == 401;//mekech m3rf b ruhk session wfet connexion 8alta
  }

  static bool isForbidden(http.Response response) {
    return response.statusCode == 403;//نت connecté لكن ما عندكش صلاحية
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

  static Map<String, String> withAuthorization({//cette méthode ajoute le token d’authentification aux en-têtes des requêtes si le token est disponible et valide. Elle prend les en-têtes existants et le token, et retourne une nouvelle map d’en-têtes avec le champ Authorization ajouté si nécessaire.
    required Map<String, String> headers,
    String? token,
  }) {
    final next = <String, String>{...headers};//copie les en-têtes existants pour ne pas les modifier directement
    if (token != null && token.trim().isNotEmpty) {
      next['Authorization'] = 'Bearer $token';
    }
    return next;
  }
}
