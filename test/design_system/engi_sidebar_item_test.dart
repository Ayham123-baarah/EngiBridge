import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/design_tokens.dart';
import 'package:engibridge/design_system/widgets/engi_sidebar_item.dart';

void main() {
  testWidgets('main and admin items share sidebar dimensions with pending count', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SizedBox(
      width: EngiSidebar.width,
      child: Padding(padding: EngiSidebar.padding, child: Column(children: [
        EngiSidebarItem(label: 'Home', icon: Icons.home_outlined, onTap: () {}),
        EngiSidebarItem(label: 'Listing reviews', icon: Icons.fact_check_outlined,
          count: 1, onTap: () => tapped = true),
        EngiSidebarItem(label: 'Back to EngiBridge', icon: Icons.arrow_back, onTap: () {}),
      ])),
    ))));
    final items = find.byType(EngiSidebarItem);
    expect(items, findsNWidgets(3));
    expect(tester.getSize(items.at(0)), tester.getSize(items.at(1)));
    expect(tester.getSize(items.at(0)), tester.getSize(items.at(2)));
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.text('Listing reviews'));
    expect(tapped, isTrue);
  });
  testWidgets('compact and expanded primary items share height and route taps', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Row(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 192, child: EngiSidebarItem(label: 'Projects',
          icon: Icons.folder_outlined, selected: true, quietSelection: true, onTap: () {})),
        SizedBox(width: 56, child: EngiSidebarItem(label: 'Projects',
          icon: Icons.folder_outlined, selected: true, quietSelection: true,
          compact: true, onTap: () => tapped = true)),
      ],
    ))));
    final items = find.byType(EngiSidebarItem);
    expect(tester.getSize(items.at(0)).height, tester.getSize(items.at(1)).height);
    expect(find.text('Projects'), findsOneWidget);
    await tester.tap(items.at(1));
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

}
