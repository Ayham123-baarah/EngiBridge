import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'services/app_preferences.dart';

import 'screens/auth_screen.dart';
import 'screens/email_verification_screen.dart';
import 'main_shell.dart';
import 'design_system/engi_theme.dart';
import 'services/auth_session.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Validate a stored NestJS JWT with GET /auth/me before granting access.
  runApp(const MyApp());
  unawaited(authSession.restore());
  unawaited(appPreferences.restore());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: appPreferences, builder: (context, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'EngiBridge',
      theme: EngiTheme.forLocale(Brightness.light, appPreferences.locale),
      darkTheme: EngiTheme.forLocale(Brightness.dark, appPreferences.locale),
      themeMode: appPreferences.themeMode,
      locale: appPreferences.locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const AuthGate(),
    ));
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
        if (!authSession.isAuthenticated) {
          return AuthScreen(initialEmail: authSession.signInEmail, initialNotice: authSession.signInNotice);
        }
        // Protected APIs independently require verified email.
        return VerificationGate(
          key: ObjectKey(authSession.user),
          session: authSession,
          verifiedChild: const MainShell(),
        );
      },
    );
  }
}

class VerificationGate extends StatefulWidget {
  const VerificationGate({
    super.key,
    required this.session,
    required this.verifiedChild,
  });

  final AuthSession session;
  final Widget verifiedChild;

  @override
  State<VerificationGate> createState() => _VerificationGateState();
}

class _VerificationGateState extends State<VerificationGate> {
  late Future<bool> _status;

  @override
  void initState() {
    super.initState();
    _status = widget.session.emailVerificationStatus();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _status,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Unable to check email verification status.'),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(() {
                        _status = widget.session.emailVerificationStatus();
                      }),
                      child: const Text('Try again'),
                    ),
                    TextButton(
                      onPressed: () async { await widget.session.signOut(); },
                      child: const Text('Back to sign in'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return snapshot.data == true
            ? widget.verifiedChild
            : EmailVerificationScreen(session: widget.session);
      },
    );
  }
}
