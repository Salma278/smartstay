import 'package:flutter/material.dart';
import 'package:smartstay/core/theme/app_theme.dart';
import 'package:smartstay/views/auth/admin_login_page.dart';
import 'package:smartstay/views/auth/forgot_password_screen.dart';
import 'package:smartstay/views/auth/login_screen.dart';
import 'package:smartstay/views/auth/register_screen.dart';
import 'package:smartstay/views/chat/message_page.dart';
import 'package:smartstay/views/dashboard/admin_dashboard_page.dart';
import 'package:smartstay/views/navigation/navigator_screen.dart';
import 'package:smartstay/views/onboarding/onboarding_screen.dart';
import 'package:smartstay/views/onboarding/splash_screen.dart';
import 'package:smartstay/views/profile/edit_profile_page.dart';
import 'package:smartstay/views/profile/profile_page.dart';
import 'package:smartstay/views/settings/change_password_page.dart';
import 'package:smartstay/views/settings/country_page.dart';
import 'package:smartstay/views/settings/favorites_page.dart';
import 'package:smartstay/views/settings/language_page.dart';
import 'package:smartstay/views/settings/location_page.dart';
import 'package:smartstay/views/settings/settings_page.dart';


final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();

  static of(BuildContext context) {}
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
      title: 'SmartStay',

      navigatorKey: navKey,

      // 🌗 THEME
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,

      // 🚀 START
      initialRoute: '/splash',

      // 📍 ROUTES
      routes: {
        // 🔹 ONBOARDING
        '/splash': (_) => const SplashScreen(),
        '/onboarding': (_) => const OnboardingScreen(),

        // 🔹 AUTH
        '/login': (_) => const LoginScreen(),
        '/register': (_) => const RegisterScreen(),
        '/forgot': (_) => const ForgotPasswordScreen(),

        // 🔹 MAIN APP
        '/NavigatorScreen': (_) => const NavigatorScreen(),

        // 🔹 SETTINGS
        '/settings': (_) => const SettingsPage(),
        '/change-password': (_) => const ChangePasswordPage(),
        '/language': (_) => const LanguagePage(),
        '/country': (_) => const CountryPage(),
        '/location': (_) => const LocationPage(),
        '/favorites': (_) => const FavoritesPage(),

        // 🔹 PROFILE
        '/profile': (_) => const ProfilePage(),
        '/edit-profile': (_) => const EditProfilePage(),

        // 🔹 CHAT
        '/messages': (_) => const MessagePage(),
        '/admin-login': (_) => const AdminLoginPage(),
        '/dashboard': (_) => const AdminDashboardPage(),
      },

      // ❌ UNKNOWN ROUTE
      onUnknownRoute: (_) => MaterialPageRoute(
        builder: (_) =>
            const Scaffold(body: Center(child: Text("Route inconnue"))),
      ),
    );
  }
}
