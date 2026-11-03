
import 'package:flutter/material.dart';

class ComponentDetailsScreen extends StatelessWidget {
  const ComponentDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Arduino Uno',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
            ),
          ),

          SizedBox(height: 20),

          Text('Category: Microcontrollers'),

          SizedBox(height: 10),

          Text('Condition: Used'),

          SizedBox(height: 10),

          Text('Price: 50 NIS'),
        ],
      ),
    );
  }
}
