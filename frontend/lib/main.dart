import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smartstay/admin/login_admin.dart';
import 'package:smartstay/admin/presentation/pages/admin_dashboard_page.dart';
import 'package:smartstay/core/auth/auth_provider.dart';
import 'package:smartstay/core/auth/protected_route.dart';
import 'package:smartstay/views/auth/forgot_password_screen.dart';
import 'package:smartstay/views/auth/login_screen.dart';
import 'package:smartstay/views/auth/register_screen.dart';
import 'package:smartstay/services/chat/firebase_push_service.dart';
import 'package:smartstay/views/bookings/my_bookings_page.dart';
import 'package:smartstay/views/colocation/colocation_details_page.dart';
import 'package:smartstay/views/colocation/colocation_page.dart';
import 'package:smartstay/views/colocation/publish_colocation_page.dart';
import 'package:smartstay/views/home/add_listing_page.dart';
import 'package:smartstay/views/navigation/navigator_screen.dart';
import 'package:smartstay/views/onboarding/onboarding_screen.dart';
import 'package:smartstay/views/payments/owner_payments_page.dart';
import 'package:smartstay/views/reservations/reservations_page.dart';
import 'package:smartstay/views/splash/splash_screen.dart';
import 'package:smartstay/services/presence_manager.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'core/constants/app_setting.dart';
import 'core/theme/app_theme.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  timeago.setLocaleMessages('fr', timeago.FrMessages());
  final firebaseReady = await _initializeFirebase();
  if (firebaseReady) {
    FirebasePushService.bindForegroundSnackbars(navKey);
  }
  runApp(const MyApp());
}

Future<bool> _initializeFirebase() async {
  try {
    await Firebase.initializeApp();
    return true;
  } catch (error) {
    if (!kIsWeb) {
      rethrow;
    }

    debugPrint(
      'Firebase web non initialisé. Ajoute lib/firebase_options.dart pour activer Firebase sur le web. Erreur: $error',
    );
    return false;
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  static MyAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<MyAppState>();

  @override
  State<MyApp> createState() => MyAppState();
}

class MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool _isDark = false;
  bool _presenceSyncInProgress = false;
  int? _activePresenceUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(PresenceManager().dispose());
    super.dispose();
  }

  void toggleTheme() {
    setState(() => _isDark = !_isDark);
  }

  void _schedulePresenceSync(AuthProvider authProvider) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncPresence(authProvider);
    });
  }

  Future<void> _syncPresence(AuthProvider authProvider) async {
    if (_presenceSyncInProgress) return;
    _presenceSyncInProgress = true;
    try {
      if (authProvider.isAuthenticated && authProvider.currentUser != null) {
        final currentUser = authProvider.currentUser!;
        if (!PresenceManager().isInitialized ||
            _activePresenceUserId != currentUser.userId) {
          await PresenceManager().initialize(
            currentUser.userId,
            authToken: authProvider.jwt,
          );
          _activePresenceUserId = currentUser.userId;
        }
      } else if (PresenceManager().isInitialized) {
        await PresenceManager().dispose();
        _activePresenceUserId = null;
      }
    } finally {
      _presenceSyncInProgress = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final userId = _activePresenceUserId;
    final presenceService = PresenceManager().service;
    if (userId == null || presenceService == null) return;

    if (state == AppLifecycleState.resumed) {
      unawaited(presenceService.startHeartbeat(userId));
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(presenceService.setOffline(userId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AuthProvider(),
      child: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          authProvider.bindNavigator(navKey);
          _schedulePresenceSync(authProvider);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: AppSetting.appName,
            navigatorKey: navKey,

            themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),

            initialRoute: kIsWeb ? '/admin/login' : '/splash',

            routes: {
              '/splash': (_) => const SplashScreen(),
              '/onboarding': (_) => const OnboardingScreen(),
              '/login': (_) => kIsWeb ? AdminLoginPage() : const LoginScreen(),
              '/admin/login': (_) => AdminLoginPage(),
              '/admin/dashboard': (_) => AdminDashboardPage(),
              '/register': (_) => const RegisterScreen(),
              '/forgot': (_) => const ForgotPasswordScreen(),
              '/NavigatorScreen': (_) => const ProtectedRoute(
                routeName: '/NavigatorScreen',
                child: NavigatorScreen(),
              ),
              '/my-bookings': (_) => const ProtectedRoute(
                routeName: '/my-bookings',
                child: MyBookingsPage(),
              ),
              '/colocation': (_) => const ProtectedRoute(
                routeName: '/colocation',
                child: ColocationPage(),
              ),
              '/colocation/publish': (_) => const ProtectedRoute(
                routeName: '/colocation/publish',
                child: PublishColocationPage(),
              ),
              '/reservations': (_) => const ProtectedRoute(
                routeName: '/reservations',
                child: ReservationsPage(),
              ),
              '/owner-payments': (_) => const ProtectedRoute(
                routeName: '/owner-payments',
                child: OwnerPaymentsPage(),
              ),
              '/add-listing': (_) => const ProtectedRoute(
                routeName: '/add-listing',
                child: AddListingPage(),
              ),
            },

            onGenerateRoute: (settings) {
              final name = settings.name;
              if (name != null && name.startsWith('/colocation/')) {
                final idPart = name.replaceFirst('/colocation/', '');
                final parsedId = int.tryParse(idPart);
                if (parsedId != null) {
                  return MaterialPageRoute(
                    builder: (_) => ProtectedRoute(
                      routeName: '/colocation/$parsedId',
                      child: ColocationDetailsPage(postId: parsedId),
                    ),
                    settings: settings,
                  );
                }
              }
              return null;
            },

            onUnknownRoute: (_) => MaterialPageRoute(
              builder: (_) =>
                  const Scaffold(body: Center(child: Text("Route inconnue"))),
            ),
          );
        },
      ),
    );
  }
}
