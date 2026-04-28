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
}

class _ProtectedRouteState extends State<ProtectedRoute> {
  bool _restoringSession = false;

  Future<void> _restoreAndRedirectIfNeeded(AuthProvider auth) async {
    if (_restoringSession) {
      return;
    }
    _restoringSession = true;
    setState(() {});
    try {
      await auth.loadSession();
      if (!mounted || auth.isAuthenticated) {
        return;
      }
      await auth.redirectToLogin(
        requestedRoute: widget.routeName,
        message: 'Reconnecte-toi pour continuer.',
      );
    } finally {
      if (mounted) {
        _restoringSession = false;
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        if (auth.isLoading || _restoringSession) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (auth.isAuthenticated) {
          return widget.child;
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _restoreAndRedirectIfNeeded(auth);
        });

        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
