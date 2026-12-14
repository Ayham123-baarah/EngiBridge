import 'dart:js_interop';
import 'package:web/web.dart' as web;

web.HTMLAudioElement? _current;
Future<void> playSound(String uri,double volume,bool error) async {
  _current?.pause();
  final audio=web.document.createElement('audio') as web.HTMLAudioElement;
  _current=audio;
  audio.src=uri;
  audio.volume=volume;
  await audio.play().toDart;
}
