import 'package:flutter/material.dart';

/// The first photo is the cover. All photos are available from details.
class ListingPhotoGallery extends StatefulWidget {
  const ListingPhotoGallery({super.key, required this.urls});
  final List<String> urls;
  @override
  State<ListingPhotoGallery> createState() => _ListingPhotoGalleryState();
}

class _ListingPhotoGalleryState extends State<ListingPhotoGallery> {
  int _selected = 0;
  @override
  Widget build(BuildContext context) {
    final urls = widget.urls;
    if (urls.isEmpty) return const Icon(Icons.image_not_supported_outlined);
    final selected = _selected < urls.length ? _selected : 0;
    return Column(children: [
      Expanded(child: Image.network(urls[selected], key: ValueKey(urls[selected]),
        fit: BoxFit.contain, errorBuilder: (_, _, _) =>
          const Center(child: Icon(Icons.broken_image_outlined)))),
      if (urls.length > 1)
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (var i = 0; i < urls.length; i++)
            ChoiceChip(label: Text('${i + 1}'), selected: selected == i,
              showCheckmark: false, onSelected: (_) => setState(() => _selected = i)),
        ]),
    ]);
  }
}
