import 'package:flutter/material.dart';
import 'package:smartstay/views/auth/forgot_password_screen.dart';
import 'package:smartstay/views/auth/login_screen.dart';
import 'package:smartstay/views/auth/register_screen.dart';
import 'package:smartstay/views/navigation/navigator_screen.dart';
import 'package:smartstay/views/onboarding/onboarding_screen.dart';
import 'package:smartstay/views/splash/splash_screen.dart';

import 'core/constants/app_setting.dart';
import 'core/theme/app_theme.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  static _MyAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<_MyAppState>();

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _isDark = false;

  void toggleTheme() {
    setState(() => _isDark = !_isDark);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppSetting.appName,
      navigatorKey: navKey,

      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),

      initialRoute: '/splash',

      routes: {
        '/splash': (_) => const SplashScreen(),
        '/login': (_) => const LoginScreen(),
        '/register': (_) => const RegisterScreen(),
        '/forgot': (_) => const ForgotPasswordScreen(),
        '/onboarding': (_) => const OnboardingScreen(),
        '/NavigatorScreen': (_) => const NavigatorScreen(),
      },

      onUnknownRoute: (_) => MaterialPageRoute(
        builder: (_) =>
            const Scaffold(body: Center(child: Text("Route inconnue"))),
      ),
    );
  }
}
