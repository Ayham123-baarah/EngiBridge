import 'dart:async';

import 'package:engibridge/services/unread_messages_counter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('refreshes on a timer, retains count on failure and stops on disposal', (tester) async {
    var calls = 0;
    var unread = 3;
    var active = true;
    var fail = false;
    final counter = UnreadMessagesCounter(
      load: () async {
        calls++;
        if (fail) throw StateError('offline');
        return unread;
      },
      canRefresh: () => active,
    );
    counter.start();
    await tester.pump();
    expect(counter.value, 3);
    unread = 0;
    await tester.pump(const Duration(seconds: 4));
    expect(counter.value, 0);
    unread = 7;
    await tester.pump(const Duration(seconds: 4));
    expect(counter.value, 7);
    fail = true;
    await tester.pump(const Duration(seconds: 4));
    expect(counter.value, 7);
    active = false;
    final paused = calls;
    await tester.pump(const Duration(seconds: 4));
    expect(calls, paused);
    counter.dispose();
    await tester.pump(const Duration(seconds: 8));
    expect(calls, paused);
  });

  testWidgets('coalesces concurrent refreshes and ignores the superseded result', (tester) async {
    final pending = <Completer<int>>[];
    final counter = UnreadMessagesCounter(
      load: () {
        final result = Completer<int>();
        pending.add(result);
        return result.future;
      },
      canRefresh: () => true,
    );
    counter.start();
    await counter.refresh();
    await counter.refresh();
    expect(pending, hasLength(1));
    pending.first.complete(12);
    await tester.pump();
    expect(counter.value, 0);
    expect(pending, hasLength(2));
    pending.last.complete(2);
    await tester.pump();
    expect(counter.value, 2);
    counter.dispose();
  });

  testWidgets('does not publish a response after the session becomes inactive', (tester) async {
    final pending = Completer<int>();
    var active = true;
    final counter = UnreadMessagesCounter(
      load: () => pending.future,
      canRefresh: () => active,
    );
    counter.start();
    active = false;
    pending.complete(9);
    await tester.pump();
    expect(counter.value, 0);
    counter.dispose();
  });
}
