//ProtectedRoute protège les pages de l’application en vérifiant si l’utilisateur est connecté, sinon il le redirige vers la page de login
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smartstay/core/auth/auth_provider.dart';

class ProtectedRoute extends StatefulWidget {
  const ProtectedRoute({
    super.key,
    required this.child,
    required this.routeName,
  });

  final Widget child;
  final String routeName;

  @override
  State<ProtectedRoute> createState() => _ProtectedRouteState();
}//Ce widget prend un enfant et le nom de la route, et affiche seulement si l’utilisateur est authentifié. Sinon, il essaie de restaurer la session, et si ça échoue, il redirige vers login.

class _ProtectedRouteState extends State<ProtectedRoute> {
  bool _restoringSession = false;

  Future<void> _restoreAndRedirectIfNeeded(AuthProvider auth) async {
    if (_restoringSession) {
      return;
    }//Éviter les appels multiples en même temps
    _restoringSession = true;
    setState(() {});
    try {
      await auth.loadSession();
      if (!mounted || auth.isAuthenticated) {
        return;
      }//Si après la tentative de restauration de session, l’utilisateur n’est toujours pas authentifié, rediriger vers login
      await auth.redirectToLogin(
        requestedRoute: widget.routeName,
        message: 'Reconnecte-toi pour continuer.',
      );//Rediriger vers login avec un message et la route demandée
    } finally {
      if (mounted) {
        _restoringSession = false;
        setState(() {});
      }
    }
  }//Cette fonction essaie de restaurer la session de l’utilisateur, et si ça échoue et que l’utilisateur n’est pas authentifié, elle redirige vers la page de login avec un message. Elle utilise un flag pour éviter les appels multiples en même temps.

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        if (auth.isLoading || _restoringSession) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );//Afficher un indicateur de chargement pendant la restauration de session

        }

        if (auth.isAuthenticated) {
          return widget.child;
        }//Si l’utilisateur est authentifié, afficher le contenu protégé

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _restoreAndRedirectIfNeeded(auth);
        });//Si l’utilisateur n’est pas authentifié, lancer la tentative de restauration de session après le rendu du frame actuel

        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
