import 'package:flutter/material.dart';

class ProjectVideoPlayer extends StatelessWidget {
  const ProjectVideoPlayer({super.key, required this.url, this.youtube = false});
  final String url;
  final bool youtube;

  @override
  Widget build(BuildContext context) => const Center(
    child: Text('Use the external player on this platform.'),
  );
}
