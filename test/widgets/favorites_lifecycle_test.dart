import 'dart:async';

import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/services/favorites_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Session extends AuthSession {
  final pending = Completer<Map<String, dynamic>>();
  int calls = 0;

  @override
  Future<Map<String, dynamic>> authorizedRequest(String method, String path,
      {Map<String, dynamic>? body}) {
    expect(method, 'GET');
    expect(path, '/favorites');
    calls++;
    return pending.future;
  }
}

class _LoadOnMount extends StatefulWidget {
  const _LoadOnMount(this.store);
  final FavoritesStore store;

  @override
  State<_LoadOnMount> createState() => _LoadOnMountState();
}

class _LoadOnMountState extends State<_LoadOnMount> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.store.load());
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  testWidgets('shared product favorites can load while a sibling mounts',
    (tester) async {
      final session = _Session();
      final store = FavoritesStore(session);
      addTearDown(session.dispose);
      addTearDown(store.dispose);

      Widget app(bool mountLoader) => MaterialApp(home: Scaffold(
        body: Column(children: [
          ListenableBuilder(listenable: store, builder: (context, child) {
            return Text(store.loading ? 'Loading favorites'
              : store.contains('catalog:42') ? 'Saved' : 'Not saved');
          }),
          if (mountLoader) _LoadOnMount(store),
        ]),
      ));

      await tester.pumpWidget(app(false));
      expect(find.text('Not saved'), findsOneWidget);
      await tester.pumpWidget(app(true));
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(find.text('Loading favorites'), findsOneWidget);
      expect(session.calls, 1);
      session.pending.complete({
        'items': [
          {'kind': 'catalog', 'id': 42},
          {'kind': 'listing', 'id': 'student-item'},
        ],
      });
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsOneWidget);
      expect(store.keys, containsAll(['catalog:42', 'listing:student-item']));
      expect(store.ready, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

  testWidgets('a deferred favorites notification is ignored after disposal',
    (tester) async {
      final session = _Session();
      final store = FavoritesStore(session);
      addTearDown(session.dispose);
      var notifications = 0;
      store.addListener(() => notifications++);
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        unawaited(store.load());
        store.dispose();
        return const SizedBox.shrink();
      })));
      session.pending.complete({'items': []});
      await tester.pumpAndSettle();
      expect(notifications, 0);
      expect(tester.takeException(), isNull);
    });
}
