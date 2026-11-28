import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_brand.dart';

void main() {
  testWidgets('brand variants fit normal navigation widths', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(children: [
          SizedBox(width: 224, child: EngiBrand(onBrown: true)),
          SizedBox(width: 156, child: EngiBrand(compact: true)),
        ]),
      ),
    ));
    expect(find.text('EngiBridge'), findsNWidgets(2));
    expect(find.text('EB'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
