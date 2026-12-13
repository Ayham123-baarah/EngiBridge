import '../l10n/engi_localization.dart';

import 'package:flutter/material.dart';

class ComponentIdentifierScreen extends StatelessWidget {
  const ComponentIdentifierScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.camera_alt_outlined, size: 60),
            SizedBox(height: 20),
            EngiText(
              'AI Component Identifier',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 15),
            Text(
              'Identify electronic components from images '
              'and explore their technical specifications.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
