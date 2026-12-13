import '../l10n/engi_localization.dart';

import 'package:flutter/material.dart';

class ProjectPlannerScreen extends StatelessWidget {
  const ProjectPlannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment_outlined, size: 60),
            SizedBox(height: 20),
            EngiText(
              'AI Project Planner',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 15),
            Text(
              'Plan your engineering project, organize tasks, '
              'and generate a Bill of Materials (BOM).',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}