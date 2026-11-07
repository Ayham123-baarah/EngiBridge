import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth_screen.dart';
import 'main_shell.dart';
import 'design_system/engi_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://igurgrwdogtszjlkdydu.supabase.co',
    publishableKey: 'sb_publishable_DAIdgku0BsoD015kQ9mXvA_XLCZ1-7W',
  );

  runApp(const MyApp());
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
      themeMode: ThemeMode.system,
      home: const AuthGate(),
    );
  }
}

/// MainShell is never shown by the app's navigation root without a session.
/// Supabase Row Level Security must ALSO protect the database on the server.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;

    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.hasData
            ? snapshot.data!.session
            : auth.currentSession;

        if (session == null) {
          return const AuthScreen();
        }

        return const MainShell();
      },
    );
  }
}
