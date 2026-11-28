
import 'package:flutter/material.dart';
import '../design_system/widgets/engi_page_scroll.dart';

import 'ai_project_advisor_screen.dart';
import 'project_planner_screen.dart';
import 'compatibility_checker_screen.dart';
import 'component_identifier_screen.dart';

enum AiToolsView {
  list,
  advisor,
  planner,
  compatibility,
  identifier,
}

class AiToolsScreen extends StatefulWidget {
  const AiToolsScreen({super.key, this.initialView = AiToolsView.list});

  final AiToolsView initialView;

  @override
  State<AiToolsScreen> createState() => _AiToolsScreenState();
}

class _AiToolsScreenState extends State<AiToolsScreen> {
  late AiToolsView currentView;

  @override
  void initState() {
    super.initState();
    currentView = widget.initialView;
  }

  void changeView(AiToolsView view) {
    setState(() {
      currentView = view;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (currentView == AiToolsView.advisor) {
      content = const AiProjectAdvisorScreen();
    } else if (currentView == AiToolsView.planner) {
      content = const ProjectPlannerScreen();
    } else if (currentView == AiToolsView.compatibility) {
      content = const CompatibilityCheckerScreen();
    } else if (currentView == AiToolsView.identifier) {
      content = const ComponentIdentifierScreen();
    } else {
      content = EngiPageScroll(padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text(
            'EngiBridge AI Tools',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Explore intelligent tools to support '
            'your engineering projects.',
          ),

          const SizedBox(height: 25),

          Card(
            child: ListTile(
              leading: const Icon(Icons.lightbulb_outline),
              title: const Text('AI Project Advisor'),
              subtitle: const Text(
                'Find the right engineering project for you',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(AiToolsView.advisor),
            ),
          ),

          Card(
            child: ListTile(
              leading: const Icon(Icons.assignment_outlined),
              title: const Text('Project Planner'),
              subtitle: const Text(
                'Plan projects and generate component lists',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(AiToolsView.planner),
            ),
          ),

          Card(
            child: ListTile(
              leading: const Icon(Icons.electrical_services),
              title: const Text('Compatibility Checker'),
              subtitle: const Text(
                'Check hardware component compatibility',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(AiToolsView.compatibility),
            ),
          ),

          Card(
            child: ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Component Identifier'),
              subtitle: const Text(
                'Identify electronic components using images',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(AiToolsView.identifier),
            ),
          ),
        ]),
      );
    }

    return Scaffold(
      body: Column(
        children: [
          if (currentView != AiToolsView.list)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => changeView(AiToolsView.list),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to AI Tools'),
              ),
            ),

          Expanded(
            child: currentView == AiToolsView.list ? content : EngiPageScroll(centerVertically: true, child: content),
          ),
        ],
      ),
    );
  }
}
