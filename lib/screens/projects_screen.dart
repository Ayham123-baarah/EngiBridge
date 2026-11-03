
import 'package:flutter/material.dart';
import 'project_details_screen.dart';
import 'add_project_screen.dart';

enum ProjectsView { list, details, add }

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  ProjectsView currentView = ProjectsView.list;

  void changeView(ProjectsView view) {
    setState(() {
      currentView = view;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (currentView == ProjectsView.details) {
      content = const ProjectDetailsScreen();
    } else if (currentView == ProjectsView.add) {
      content = const AddProjectScreen();
    } else {
      content = ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Engineering Projects',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: () => changeView(ProjectsView.add),
              icon: const Icon(Icons.add),
              label: const Text('Add Project'),
            ),
          ),

          const SizedBox(height: 20),

          Card(
            child: ListTile(
              leading: const Icon(Icons.home),
              title: const Text('Smart Home System'),
              subtitle: const Text(
                'Control home appliances using Arduino and sensors.',
              ),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () => changeView(ProjectsView.details),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      body: Column(
        children: [
          if (currentView != ProjectsView.list)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => changeView(ProjectsView.list),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to Projects'),
              ),
            ),

          Expanded(child: content),
        ],
      ),
    );
  }
}
