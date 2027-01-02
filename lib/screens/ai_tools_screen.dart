import '../l10n/engi_localization.dart';

import 'package:flutter/material.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../models/advisor_result.dart';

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
  const AiToolsScreen({super.key, this.initialView = AiToolsView.list, this.searchQuery = '', this.onOpenSource});

  final Future<void> Function(AdvisorSource)? onOpenSource;
  final AiToolsView initialView;
  final String searchQuery;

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

  @override
  void didUpdateWidget(covariant AiToolsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchQuery != widget.searchQuery && widget.searchQuery.trim().isNotEmpty) {
      currentView = AiToolsView.list;
    }
  }

  bool _matches(String text) {
    final words = widget.searchQuery.toLowerCase().trim().split(RegExp(r'\s+'));
    final translated = engiArabic.entries.where((entry) => text.contains(entry.key) && entry.key.length > 4).map((entry) => entry.value).join(' ');
    return words.every((word) => '$text $translated'.toLowerCase().contains(word));
  }

  static const _toolSearchText = [
    'AI Project Advisor Find the right engineering project for you',
    'Project Planner Plan projects and generate component lists',
    'Compatibility Checker Check hardware component compatibility',
    'Component Identifier Identify electronic components using images',
  ];

  void changeView(AiToolsView view) {
    setState(() {
      currentView = view;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (currentView == AiToolsView.advisor) {
      content = AiProjectAdvisorScreen(onOpenSource: widget.onOpenSource);
    } else if (currentView == AiToolsView.planner) {
      content = ProjectPlannerScreen(onOpenSource: widget.onOpenSource);
    } else if (currentView == AiToolsView.compatibility) {
      content = const CompatibilityCheckerScreen();
    } else if (currentView == AiToolsView.identifier) {
      content = const ComponentIdentifierScreen();
    } else {
      content = EngiPageScroll(padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const EngiText(
            'EngiBridge AI Tools',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 10),

          const EngiText(
            'Explore intelligent tools to support your engineering projects.',
          ),

          const SizedBox(height: 25),
          if (!_toolSearchText.any(_matches)) const EngiText('No matching tools.'),

          if (_matches(_toolSearchText[0])) Card(
            child: ListTile(
              leading: const Icon(Icons.lightbulb_outline),
              title: const EngiText('AI Project Advisor'),
              subtitle: const EngiText(
                'Find the right engineering project for you',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(AiToolsView.advisor),
            ),
          ),

          if (_matches(_toolSearchText[1])) Card(
            child: ListTile(
              leading: const Icon(Icons.assignment_outlined),
              title: const EngiText('Project Planner'),
              subtitle: const EngiText(
                'Plan projects and generate component lists',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(AiToolsView.planner),
            ),
          ),

          if (_matches(_toolSearchText[2])) Card(
            child: ListTile(
              leading: const Icon(Icons.electrical_services),
              title: const EngiText('Compatibility Checker'),
              subtitle: const EngiText(
                'Check hardware component compatibility',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(AiToolsView.compatibility),
            ),
          ),

          if (_matches(_toolSearchText[3])) Card(
            child: ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const EngiText('Component Identifier'),
              subtitle: const EngiText(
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
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => changeView(AiToolsView.list),
                icon: const Icon(Icons.arrow_back),
                label: const EngiText('Back to AI Tools'),
              ),
            ),

          Expanded(
            child: currentView == AiToolsView.list || currentView == AiToolsView.advisor || currentView == AiToolsView.planner
                ? content : EngiPageScroll(centerVertically: true, child: content),
          ),
        ],
      ),
    );
  }
}
