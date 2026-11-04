
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  // ID of the selected component
  int? selectedComponentId;

  late Future<List<Map<String, dynamic>>> componentsFuture;

  @override
  void initState() {
    super.initState();
    componentsFuture = fetchComponents();
  }

  // Fetch components from Supabase
  Future<List<Map<String, dynamic>>> fetchComponents() async {
    final data = await Supabase.instance.client
        .from('components')
        .select('id, name, manufacturer, model_number, category')
        .order('id', ascending: true);

    return List<Map<String, dynamic>>.from(data);
  }

  // Refresh components
  void refreshComponents() {
    setState(() {
      componentsFuture = fetchComponents();
    });
  }

  // Navigate between views
  void changeView(ComponentsView view) {
    setState(() {
      currentView = view;

      if (view == ComponentsView.list) {
        selectedComponentId = null;
      }
    });
  }

  // Open selected component details
  void openComponentDetails(int componentId) {
    setState(() {
      selectedComponentId = componentId;
      currentView = ComponentsView.details;
    });
  }

  // Build components list
  Widget buildComponentsList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Electronic Components',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: () => changeView(ComponentsView.add),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Component'),
                  ),

                  const SizedBox(width: 10),

                  IconButton(
                    onPressed: refreshComponents,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Refresh Components',
                  ),
                ],
              ),
            ],
          ),
        ),

        // Display components from Supabase
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: componentsFuture,
            builder: (context, snapshot) {
              // Loading state
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              // Error state
              if (snapshot.hasError) {
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 40,
                          color: Colors.red,
                        ),

                        const SizedBox(height: 12),

                        const Text(
                          'Failed to load components',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          '${snapshot.error}',
                          textAlign: TextAlign.center,
                        ),

                        const SizedBox(height: 12),

                        ElevatedButton(
                          onPressed: refreshComponents,
                          child: const Text('Try Again'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final components = snapshot.data ?? [];

              // Empty database
              if (components.isEmpty) {
                return const Center(
                  child: Text('No components found'),
                );
              }

              // Components list
              return ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                ),
                itemCount: components.length,
                itemBuilder: (context, index) {
                  final component = components[index];

                  final componentId =
                      (component['id'] as num).toInt();

                  final name =
                      component['name']?.toString() ??
                      'Unnamed Component';

                  final category =
                      component['category']?.toString() ??
                      'Uncategorized';

                  final manufacturer =
                      component['manufacturer']?.toString() ??
                      'Unknown';

                  final model =
                      component['model_number']?.toString() ?? '';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const Icon(
                        Icons.memory,
                        color: Colors.blue,
                      ),

                      title: Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      subtitle: Text(
                        '$category\n$manufacturer - $model',
                      ),

                      isThreeLine: true,

                      trailing: const Icon(
                        Icons.arrow_forward_ios,
                        size: 18,
                      ),

                      // Open details for the selected component
                      onTap: () {
                        openComponentDetails(componentId);
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    // Component details
    if (currentView == ComponentsView.details &&
        selectedComponentId != null) {
      content = ComponentDetailsScreen(
        key: ValueKey(selectedComponentId),
        componentId: selectedComponentId!,
      );
    }

    // Add component
    else if (currentView == ComponentsView.add) {
      content = const AddComponentScreen();
    }

    // Components list
    else {
      content = buildComponentsList();
    }

    return Scaffold(
      body: Column(
        children: [
          // Back button
          if (currentView != ComponentsView.list)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  changeView(ComponentsView.list);
                },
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
