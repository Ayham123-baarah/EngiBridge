import 'dart:async';
import 'package:flutter/foundation.dart';

/// A single autoplay beat for carousels on the same page.
class EngiCarouselClock {
  EngiCarouselClock({this.active = true}) {
    _timer = Timer.periodic(interval, (_) => tick());
  }

  static const interval = Duration(seconds: 6);
  static const transitionDuration = Duration(milliseconds: 520);
  bool active;
  late final Timer _timer;
  final _participants = <VoidCallback, bool Function()>{};

  void attach(VoidCallback advance, {required bool Function() isBusy}) {
    _participants[advance] = isBusy;
  }

  void detach(VoidCallback advance) => _participants.remove(advance);

  @visibleForTesting
  void tick() {
    if (!active || _participants.values.any((busy) => busy())) return;
    for (final advance in List<VoidCallback>.of(_participants.keys)) {
      advance();
    }
  }

  void dispose() {
    _timer.cancel();
    _participants.clear();
  }
}
