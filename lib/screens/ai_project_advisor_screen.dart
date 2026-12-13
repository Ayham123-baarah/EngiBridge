import '../l10n/engi_localization.dart';

import 'package:flutter/material.dart';

class AiProjectAdvisorScreen extends StatelessWidget {
  const AiProjectAdvisorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lightbulb_outline, size: 60),
            SizedBox(height: 20),
            EngiText(
              'AI Project Advisor',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 15),
            Text(
              'Discover engineering project ideas based on '
              'your interests, skills, and budget.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
