import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../services/auth_session.dart';

/// Fetch private images with authorization, never through a public image URL.
class PrivateListingPhoto extends StatefulWidget {
  const PrivateListingPhoto({super.key, required this.path});
  final String path;
  @override
  State<PrivateListingPhoto> createState() => _PrivateListingPhotoState();
}

class _PrivateListingPhotoState extends State<PrivateListingPhoto> {
  late Future<Uint8List> _bytes;
  @override
  void initState() {
    super.initState();
    _bytes = authSession.privateListingImage(widget.path);
  }
  @override
  void didUpdateWidget(covariant PrivateListingPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _bytes = authSession.privateListingImage(widget.path);
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _bytes,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      }
      if (!snapshot.hasData || snapshot.hasError) {
        return const Center(child: Icon(Icons.broken_image_outlined));
      }
      return Image.memory(snapshot.data!, fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined)));
    },
  );
}
