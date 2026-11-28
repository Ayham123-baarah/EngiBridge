import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/widgets/seller_contact_dialog.dart';

void main() {
  for (final width in [360.0, 1100.0]) {
    testWidgets('seller contact settings render and save at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, dynamic>? saved;
      await tester.pumpWidget(MaterialApp(home: SellerContactPage(
        displayName: 'Test seller',
        loadContact: () async => {'whatsappNumber': null, 'shareWhatsapp': false},
        saveContact: (body) async { saved = body; },
      )));
      await tester.pumpAndSettle();
      expect(find.text('Test seller'), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '+12025550123');
      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Shared when saved'), findsOneWidget);
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(saved, {'whatsappNumber': '+12025550123', 'shareWhatsapp': true});
      expect(tester.takeException(), isNull);
    });
  }
}
