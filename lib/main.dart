import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/auth_screen.dart';
import 'main_shell.dart';
import 'design_system/engi_theme.dart';
import 'services/auth_session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Validate a stored NestJS JWT with GET /auth/me before granting access.
  runApp(const MyApp());
  unawaited(authSession.restore());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'EngiBridge',
      theme: EngiTheme.light,
      darkTheme: EngiTheme.dark,
      // Review the approved light palette independently of OS appearance.
      themeMode: ThemeMode.light,
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authSession,
      builder: (context, _) {
        if (authSession.initializing) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return authSession.isAuthenticated
            ? const MainShell()
            : const AuthScreen();
      },
    );
  }
}
