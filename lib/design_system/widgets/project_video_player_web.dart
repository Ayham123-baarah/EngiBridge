import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

/// Browser-native controls for project demos; the parent validates media URLs.
class ProjectVideoPlayer extends StatefulWidget {
  const ProjectVideoPlayer({super.key, required this.url, this.youtube = false});
  final String url;
  final bool youtube;

  @override
  State<ProjectVideoPlayer> createState() => _ProjectVideoPlayerState();
}

class _ProjectVideoPlayerState extends State<ProjectVideoPlayer> {
  web.HTMLVideoElement? _video;
  web.HTMLIFrameElement? _frame;

  @override
  void dispose() {
    _video?.pause();
    _video?.removeAttribute('src');
    _video?.load();
    _frame?.removeAttribute('src');
    super.dispose();
  }

  void _configure(Object element) {
    if (widget.youtube) {
      final frame = element as web.HTMLIFrameElement;
      _frame = frame;
      frame
        ..src = widget.url
        ..title = 'Project demo on YouTube'
        ..setAttribute('allowfullscreen', '')
        ..setAttribute('allow', 'encrypted-media; picture-in-picture; fullscreen')
        ..setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
      frame.style
        ..width = '100%'
        ..height = '100%'
        ..border = '0';
    } else {
      final video = element as web.HTMLVideoElement;
      _video = video;
      video
        ..controls = true
        ..autoplay = false
        ..playsInline = true
        ..preload = 'metadata'
        ..setAttribute('aria-label', 'Project demo video')
        ..src = widget.url;
      video.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'contain'
        ..backgroundColor = 'black';
    }
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: widget.youtube ? 'iframe' : 'video',
    onElementCreated: _configure,
  );
}
