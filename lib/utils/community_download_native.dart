import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';

Future<void> saveCommunityFile(Uint8List bytes, String filename, String mime) async {
  final location = await getSaveLocation(suggestedName: filename);
  if (location == null) return;
  await XFile.fromData(bytes, name: filename, mimeType: mime).saveTo(location.path);
}
