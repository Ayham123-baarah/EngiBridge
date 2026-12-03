import 'package:engibridge/services/messaging_visibility.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('visible unfocused windows refresh but never acknowledge reads', () {
    expect(messagingCanRefresh(AppLifecycleState.inactive), isTrue);
    expect(messagingCanAcknowledge(AppLifecycleState.inactive), isFalse);
    expect(messagingCanRefresh(AppLifecycleState.resumed), isTrue);
    expect(messagingCanAcknowledge(AppLifecycleState.resumed), isTrue);
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.detached]) {
      expect(messagingCanRefresh(state), isFalse);
      expect(messagingCanAcknowledge(state), isFalse);
    }
  });
}
