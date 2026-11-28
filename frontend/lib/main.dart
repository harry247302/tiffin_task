import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'api/api_client.dart';
import 'screens/admin_screen.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

/// True when the app was opened at <base-url>/admin.
bool get _isAdminPath => Uri.base.pathSegments.isNotEmpty && Uri.base.pathSegments.first == 'admin';

Future<void> main() async {
  usePathUrlStrategy(); // clean URLs: /admin instead of /#/admin
  WidgetsFlutterBinding.ensureInitialized();
  await api.loadSession();
  api.onUnauthorized = () {
    navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => _isAdminPath ? const AdminGate() : const LoginScreen()), (_) => false);
  };
  runApp(const TiffinApp());
}

class TiffinApp extends StatelessWidget {
  const TiffinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tiffin Service',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1DB35B), primary: const Color(0xFF1DB35B)),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black87,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            titleTextStyle: TextStyle(color: Colors.black87, fontSize: 18, fontWeight: FontWeight.w600)),
        navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: Colors.white, indicatorColor: Color(0xFFD8F3E3)),
        filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1DB35B),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14))),
        outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1DB35B),
                side: const BorderSide(color: Color(0xFF1DB35B)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)))),
        inputDecorationTheme: InputDecorationTheme(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
      ),
      home: _isAdminPath
          ? const AdminGate()
          : (api.isLoggedIn ? const HomeShell() : const LoginScreen()),
    );
  }
}
