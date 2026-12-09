import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_stack.dart';

class _Probe extends StatefulWidget {
  const _Probe(this.index, this.created, this.disposed);
  final int index;
  final List<int> created, disposed;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  int count = 0;
  @override
  void initState() {
    super.initState();
    widget.created.add(widget.index);
  }
  @override
  void dispose() {
    widget.disposed.add(widget.index);
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Center(child: TextButton(
    onPressed: () => setState(() => count++),
    child: Text('Page ${widget.index}: $count')));
}

void main() {
  testWidgets('browse pages are lazy and retain their state across navigation', (tester) async {
    final created = <int>[], disposed = <int>[];
    Widget app(int index) => MaterialApp(home: Scaffold(body: EngiWorkspaceStack(
      index: index, pageCount: 3, retainedIndices: const {0, 1},
      pageBuilder: (i) => _Probe(i, created, disposed),
    )));
    await tester.pumpWidget(app(0));
    expect(created, [0]);
    await tester.tap(find.text('Page 0: 0'));
    await tester.pump();
    await tester.pumpWidget(app(1));
    expect(created, [0, 1]);
    expect(find.text('Page 0: 1'), findsNothing);
    await tester.pumpWidget(app(2));
    expect(created, [0, 1, 2]);
    await tester.pumpWidget(app(0));
    expect(find.text('Page 0: 1'), findsOneWidget);
    expect(disposed, [2]);
    await tester.pumpWidget(app(1));
    expect(created, [0, 1, 2]);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(disposed, unorderedEquals([0, 1, 2]));
  });
}
