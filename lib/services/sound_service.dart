import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'app_preferences.dart';
import 'sound_output_native.dart' if (dart.library.js_interop) 'sound_output_web.dart' as output;

enum EngiSound { interaction, send, incoming, notification, success, error }

class SoundService {
  final _cache = <EngiSound,String>{};
  final _last = <EngiSound,DateTime>{};
  void play(EngiSound sound) {
    final category = switch(sound) {
      EngiSound.success || EngiSound.error => 'feedback',
      _ => sound.name,
    };
    if (!appPreferences.soundEnabled(category) || appPreferences.soundVolume<=0) return;
    final now=DateTime.now();
    if (now.difference(_last[sound] ?? DateTime.fromMillisecondsSinceEpoch(0)).inMilliseconds<220) return;
    _last[sound]=now;
    unawaited(_play(sound));
  }

  Future<T> feedback<T>(Future<T> Function() operation,EngiSound sound) async {
    try {
      final result=await operation();
      play(sound);
      return result;
    } catch (_) {
      play(EngiSound.error);
      rethrow;
    }
  }

  Future<void> _play(EngiSound sound) async {
    try {
      final uri = _cache.putIfAbsent(sound,() => 'data:audio/wav;base64,${base64Encode(engiSoundWave(sound))}');
      await output.playSound(uri,appPreferences.soundVolume,sound==EngiSound.error);
    } catch (_) { /* Audio must never interrupt the action, including browser autoplay restrictions. */ }
  }
}

Uint8List engiSoundWave(EngiSound sound) {
  const rate=22050;
  final notes = switch(sound) {
    EngiSound.interaction => const [(620.0,790.0,.075)],
    EngiSound.send => const [(420.0,860.0,.13)],
    EngiSound.incoming => const [(690.0,690.0,.10),(930.0,930.0,.12)],
    EngiSound.notification => const [(540.0,540.0,.10),(810.0,810.0,.14)],
    EngiSound.success => const [(520.0,520.0,.08),(660.0,660.0,.08),(880.0,880.0,.14)],
    EngiSound.error => const [(400.0,330.0,.12),(300.0,260.0,.10)],
  };
  final samples=<int>[];
  for (final (start,end,duration) in notes) {
    final n=(rate*duration).round();
    var phase=0.0;
    for (var i=0;i<n;i++) {
      final t=i/n;
      phase+=2*math.pi*(start+(end-start)*t)/rate;
      final envelope=math.sin(math.pi*t)*math.exp(-2*t);
      samples.add((math.sin(phase)*envelope*11000).round());
    }
    samples.addAll(List.filled((rate*.018).round(),0));
  }
  final b=ByteData(44+samples.length*2);
  void tag(int offset,String name) { for(var i=0;i<name.length;i++) { b.setUint8(offset+i,name.codeUnitAt(i)); } }
  tag(0,'RIFF'); b.setUint32(4,b.lengthInBytes-8,Endian.little); tag(8,'WAVE'); tag(12,'fmt ');
  b.setUint32(16,16,Endian.little); b.setUint16(20,1,Endian.little); b.setUint16(22,1,Endian.little);
  b.setUint32(24,rate,Endian.little); b.setUint32(28,rate*2,Endian.little);
  b.setUint16(32,2,Endian.little); b.setUint16(34,16,Endian.little); tag(36,'data');
  b.setUint32(40,samples.length*2,Endian.little);
  for(var i=0;i<samples.length;i++) { b.setInt16(44+i*2,samples[i],Endian.little); }
  return b.buffer.asUint8List();
}
final soundService=SoundService();
