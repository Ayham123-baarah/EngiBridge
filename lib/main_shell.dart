
import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/projects_screen.dart';
import 'screens/components_screen.dart';
import 'screens/ai_tools_screen.dart';
import 'screens/login_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int currentIndex = 0;
  int navigationVersion = 0;

  final List<Widget> pages = const [
    HomeScreen(),
    ProjectsScreen(),
    ComponentsScreen(),
    AiToolsScreen(),
    LoginScreen(),
  ];

  void changePage(int index) {
    setState(() {
      currentIndex = index;
      navigationVersion++;
    });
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
          TextButton(
            onPressed: () => changePage(4),
            child: const Text('Login'),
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
