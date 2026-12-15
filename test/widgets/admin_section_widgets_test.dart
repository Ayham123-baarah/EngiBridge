import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:engibridge/screens/admin_section_widgets.dart';

void main() {
  for (final width in [360.0, 1200.0]) {
    testWidgets('admin surfaces adapt at width $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var taps = 0;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AdminStats(items: [
            AdminStat('Catalog components', 50, Icons.memory, onTap: () => taps++),
            const AdminStat('Categories', 10, Icons.category_outlined),
            const AdminStat('Pending listings', null, Icons.fact_check_outlined),
            const AdminStat('Suppliers', 1, Icons.storefront_outlined),
          ]),
          const SizedBox(height: 16),
          const AdminSection(title: 'All components', description: 'Manage the engineering component catalog.',
            count: 0, children: [
              AdminEmpty(title: 'No matching components.', description: 'Try another search or filter.'),
            ]),
        ]),
      ))));
      expect(find.text('50'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
      expect(find.text('No matching components.'), findsOneWidget);
      await tester.tap(find.text('Catalog components'));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
