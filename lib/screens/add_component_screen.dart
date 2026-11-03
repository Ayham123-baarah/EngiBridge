
import 'package:flutter/material.dart';

class AddComponentScreen extends StatelessWidget {
  const AddComponentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'Add New Electronic Component',
        style: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
