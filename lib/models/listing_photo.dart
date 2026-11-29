import 'dart:typed_data';

/// In-memory selection; bytes are not persisted until the seller submits.
class ListingPhoto {
  const ListingPhoto({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
  static const maxCount = 5;
  static const maxBytes = 25 * 1024 * 1024;
}
