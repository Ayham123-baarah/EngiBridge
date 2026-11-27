import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_latest_project.dart';

void main() {
  for (final width in [320.0, 800.0]) {
    testWidgets('latest project empty state fits width $width', (tester) async {
      var browsed = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: width, child: EngiLatestProject(
            onBrowse: () => browsed = true,
          )),
        )),
      ));
      expect(find.text('Latest project'), findsOneWidget);
      expect(find.textContaining('under development'), findsOneWidget);
      await tester.tap(find.text('Browse projects'));
      expect(browsed, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
