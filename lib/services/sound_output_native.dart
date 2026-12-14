import 'package:flutter/services.dart';
Future<void> playSound(String uri,double volume,bool error) => SystemSound.play(error?SystemSoundType.alert:SystemSoundType.click);
