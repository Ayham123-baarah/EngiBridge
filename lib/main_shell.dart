import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/home_screen.dart';
import 'screens/projects_screen.dart';
import 'screens/components_screen.dart';
import 'screens/ai_tools_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int currentIndex = 0;
  int navigationVersion = 0;
  bool _isSigningOut = false;

  final List<Widget> pages = const [
    HomeScreen(),
    ProjectsScreen(),
    ComponentsScreen(),
    AiToolsScreen(),
  ];

  void changePage(int index) {
    setState(() {
      currentIndex = index;
      navigationVersion++;
    });
  }

  Future<void> _signOut() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);

    try {
      await Supabase.instance.client.auth.signOut();
      // AuthGate in main.dart detects the signed-out session
      // and automatically shows AuthScreen.
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not sign out: ${error.message}')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not sign out. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('EngiBridge'),
        actions: [
          TextButton(
            onPressed: () => changePage(0),
            child: const Text('Home'),
          ),
          TextButton(
            onPressed: () => changePage(1),
            child: const Text('Projects'),
          ),
          TextButton(
            onPressed: () => changePage(2),
            child: const Text('Components'),
          ),
          TextButton(
            onPressed: () => changePage(3),
            child: const Text('AI Tools'),
          ),
          TextButton.icon(
            onPressed: _isSigningOut ? null : _signOut,
            icon: _isSigningOut
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout, size: 18),
            label: const Text('Logout'),
          ),
        ],
      ),
      body: KeyedSubtree(
        key: ValueKey<int>(navigationVersion),
        child: pages[currentIndex],
      ),
    );
  }
}
