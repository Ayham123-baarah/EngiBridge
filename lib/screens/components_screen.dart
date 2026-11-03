
import 'package:flutter/material.dart';
import 'component_details_screen.dart';
import 'add_component_screen.dart';

enum ComponentsView { list, details, add }

class ComponentsScreen extends StatefulWidget {
  const ComponentsScreen({super.key});

  @override
  State<ComponentsScreen> createState() => _ComponentsScreenState();
}

class _ComponentsScreenState extends State<ComponentsScreen> {
  ComponentsView currentView = ComponentsView.list;

  void changeView(ComponentsView view) {
    setState(() {
      currentView = view;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (currentView == ComponentsView.details) {
      content = const ComponentDetailsScreen();
    } else if (currentView == ComponentsView.add) {
      content = const AddComponentScreen();
    } else {
      content = ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Electronic Components',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: () => changeView(ComponentsView.add),
              icon: const Icon(Icons.add),
              label: const Text('Add Component'),
            ),
          ),

          const SizedBox(height: 20),

          Card(
            child: ListTile(
              leading: const Icon(Icons.memory),
              title: const Text('Arduino Uno'),
              subtitle: const Text(
                'Microcontroller - Used - 50 NIS',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(ComponentsView.details),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      body: Column(
        children: [
          if (currentView != ComponentsView.list)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => changeView(ComponentsView.list),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to Components'),
              ),
            ),

          Expanded(
            child: content,
          ),
        ],
      ),
    );
  }
}
