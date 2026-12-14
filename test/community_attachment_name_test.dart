import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/utils/community_attachment_name.dart';

void main() {
  test('recovers valid UTF-8 Arabic filenames and falls back for broken PDFs', () {
    const original = 'مشروع هندسي.pdf';
    expect(communityAttachmentName(latin1.decode(utf8.encode(original)), 'application/pdf'), original);
    expect(communityAttachmentName('Ù', 'application/pdf'), 'document.pdf');
    expect(communityAttachmentName('notes.pdf', 'application/pdf'), 'notes.pdf');
  });
}
