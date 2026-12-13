import '../l10n/engi_localization.dart';

import 'package:flutter/material.dart';

class CompatibilityCheckerScreen extends StatelessWidget {
  const CompatibilityCheckerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.electrical_services, size: 60),
            SizedBox(height: 20),
            EngiText(
              'Compatibility Checker',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 15),
            Text(
              'Check compatibility between electronic components '
              'and identify potential hardware conflicts.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
