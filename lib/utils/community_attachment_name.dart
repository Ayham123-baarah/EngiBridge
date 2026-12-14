import 'dart:convert';

String communityAttachmentName(String raw, String mime) {
  var name = raw.trim();
  if (name.codeUnits.any((c) => c >= 0x80 && c <= 0xff) && name.codeUnits.every((c) => c <= 0xff)) {
    try { name = utf8.decode(latin1.encode(name)); } on FormatException { /* Possibly genuine Latin-1. */ }
  }
  if (mime == 'application/pdf' && (!name.toLowerCase().endsWith('.pdf') || RegExp(r'[\u0080-\u009f]|[ÃÂÙØ][\u0080-\u00ff]').hasMatch(name))) return 'document.pdf';
  if (mime == 'image/webp' && !name.toLowerCase().endsWith('.webp')) return 'image.webp';
  return name.isEmpty ? 'attachment.txt' : name;
}
