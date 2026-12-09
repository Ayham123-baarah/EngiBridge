import 'dart:async';

import 'package:engibridge/services/hardware_projects_repository.dart';
import 'package:engibridge/services/project_favorites_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends HardwareProjectsRepository {
  final pending = Completer<Set<String>>();
  int calls = 0;

  @override
  Future<Set<String>> savedIds() {
    calls++;
    return pending.future;
  }
}

class _LoadOnMount extends StatefulWidget {
  const _LoadOnMount(this.store);
  final ProjectFavoritesStore store;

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
  testWidgets('mounting a sibling can load shared project bookmarks safely',
    (tester) async {
      final repository = _Repository();
      final store = ProjectFavoritesStore(repository);
      addTearDown(store.dispose);
      Widget app(bool mountLoader) => MaterialApp(home: Scaffold(
        body: Column(children: [
          ListenableBuilder(listenable: store, builder: (context, child) {
            return Text(store.loading ? 'Loading bookmarks'
              : store.contains('p1') ? 'Saved' : 'Not saved');
          }),
          if (mountLoader) _LoadOnMount(store),
        ]),
      ));

      await tester.pumpWidget(app(false));
      expect(find.text('Not saved'), findsOneWidget);
      await tester.pumpWidget(app(true));
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(find.text('Loading bookmarks'), findsOneWidget);
      expect(repository.calls, 1);
      repository.pending.complete({'p1'});
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsOneWidget);
      expect(store.ready, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
}
