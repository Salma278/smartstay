//gère le flux d’authentification en Flutter en détectant les erreurs de session, en forçant la déconnexion et en redirigeant vers la page de connexion si nécessaire.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smartstay/core/auth/auth_provider.dart';
import 'package:smartstay/services/auth/api_auth_repository.dart';

class AuthFlow {
  AuthFlow._();

  static bool isSessionExpiredError(Object? error) {
    final message = error?.toString().toLowerCase() ?? '';
    return message.contains('session expir') ||
        message.contains('reconnecte-toi') ||
        message.contains('401');
  }//vérifie si une erreur est liée à une session expirée en analysant le message d’erreur. Elle regarde si le message contient des mots-clés comme "session expirée", "reconnecte-toi" ou "401", ce qui indique généralement que la session de l’utilisateur n’est plus valide.

  static Future<void> logoutAndRedirectToLogin(
    BuildContext context, {
    ApiAuthRepository? authRepository,
    String? message,
  }) async {
    final provider = context.read<AuthProvider>();
    if (provider.isAuthenticated) {
      await provider.logout(message: message);
      return;
    }//Si user est déjà déconnecté, on s’assure de nettoyer la session et rediriger vers login
    final repository = authRepository ?? ApiAuthRepository();
    await repository.clearSession();
    if (context.mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    }
  }//Cette fonction force la déconnexion de l’utilisateur en nettoyant la session et en redirigeant vers la page de login. Elle vérifie d’abord si l’utilisateur est déjà authentifié, et si oui, elle utilise le provider pour se déconnecter proprement. Sinon, elle utilise le repository pour nettoyer la session directement. Enfin, elle redirige vers la page de login en supprimant toutes les routes précédentes.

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
  }//Cette fonction vérifie si l’utilisateur est authentifié, et si ce n’est pas le cas, elle essaie de restaurer la session. Si après la tentative de restauration, l’utilisateur n’est toujours pas authentifié, elle redirige vers la page de login avec un message et la route demandée. Elle retourne true si l’utilisateur est authentifié à la fin du processus, sinon false.
}
