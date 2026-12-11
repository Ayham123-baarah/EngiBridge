import 'package:flutter/material.dart';
import 'engi_product_card.dart';

class ListingPhotoGallery extends StatefulWidget {
  const ListingPhotoGallery({super.key, required this.urls});
  final List<String> urls;
  @override
  State<ListingPhotoGallery> createState() => _ListingPhotoGalleryState();
}
class _ListingPhotoGalleryState extends State<ListingPhotoGallery> {
  int _selected = 0;
  Widget _photo(String url) => Image.network(url, key: ValueKey(url),
    fit: BoxFit.contain, webHtmlElementStrategy: EngiProductCard.imageStrategy(url),
    errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined)));
  Future<void> _open(int index) async {
    final urls = widget.urls;
    await showDialog<void>(context: context, builder: (context) => Dialog.fullscreen(
      child: StatefulBuilder(builder: (context, update) => Scaffold(
        appBar: AppBar(title: Text('Photo ${index + 1} of ${urls.length}'),
          actions: [IconButton(tooltip: 'Close gallery', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))]),
        body: Column(children: [
          Expanded(child: ColoredBox(color: Colors.white, child: SizedBox.expand(
            child: InteractiveViewer(key: ValueKey(index), maxScale: 4, child: _photo(urls[index]))))),
          if (urls.length > 1) SafeArea(top: false, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(tooltip: 'Previous photo', onPressed: index == 0 ? null : () => update(() => index--), icon: const Icon(Icons.chevron_left)),
            Text('${index + 1} / ${urls.length}'),
            IconButton(tooltip: 'Next photo', onPressed: index == urls.length - 1 ? null : () => update(() => index++), icon: const Icon(Icons.chevron_right)),
          ])),
        ]),
      )),
    ));
    if (mounted && index < widget.urls.length) setState(() => _selected = index);
  }
  @override
  Widget build(BuildContext context) {
    final urls = widget.urls;
    if (urls.isEmpty) return const Icon(Icons.image_not_supported_outlined);
    final selected = _selected < urls.length ? _selected : 0;
    return Column(children: [
      Expanded(child: Stack(fit: StackFit.expand, children: [
        InkWell(onTap: () => _open(selected), child: _photo(urls[selected])),
        Positioned(top: 2, right: 2, child: Material(
          color: Colors.white.withValues(alpha: .95), shape: const CircleBorder(side: BorderSide(color: Colors.black12)),
          child: IconButton(tooltip: 'Enlarge photo', onPressed: () => _open(selected),
            icon: const Icon(Icons.fullscreen, size: 21)))),
      ])),
      if (urls.length > 1) SizedBox(height: 68, child: SingleChildScrollView(
        scrollDirection: Axis.horizontal, child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < urls.length; i++) Padding(padding: const EdgeInsets.all(3),
            child: Semantics(label: 'Photo ${i + 1}', selected: i == selected, button: true,
              child: InkWell(onTap: () => setState(() => _selected = i), child: Container(
                width: 60, height: 60, padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: i == selected
                  ? Theme.of(context).colorScheme.primary : Colors.black12, width: i == selected ? 2 : 1)),
                child: _photo(urls[i]))))),
        ]),
      )),
    ]);
  }
}
