import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/services/sound_service.dart';
import 'package:engibridge/utils/community_counts.dart';

void main() {
  test('all sounds are short distinct PCM wave files', () {
    final unique=<String>{};
    for(final sound in EngiSound.values) {
      final bytes=engiSoundWave(sound);
      expect(ascii.decode(bytes.take(4).toList()),'RIFF');
      expect(ascii.decode(bytes.skip(8).take(4).toList()),'WAVE');
      expect(bytes.length,lessThan(22050*2));
      unique.add(base64Encode(bytes));
    }
    expect(unique.length,EngiSound.values.length);
  });
  test('like counts use one simple singular/plural label', () {
    expect(communityLikeCount(0),'No likes yet');
    expect(communityLikeCount(1),'1 like');
    expect(communityLikeCount(2),'2 likes');
    expect(communityLikeCount(2,arabic:true),'إعجابان');
  });
}
