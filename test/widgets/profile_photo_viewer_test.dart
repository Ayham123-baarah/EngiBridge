import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/profile_identity_header.dart';
import 'package:engibridge/models/profile_identity.dart';

void main() {
  testWidgets('both profile photo types open a contained zoomable viewer', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const identity = ProfileIdentity(id: 'member', name: 'Test Student',
      username: 'test.student', avatarUrl: 'https://example.invalid/avatar.webp',
      coverUrl: 'https://example.invalid/cover.webp');
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: ProfileIdentityHeader(name: 'Test Student', identity: identity),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('@test.student'), findsOneWidget);
    expect(find.byTooltip('Copy username'), findsOneWidget);
    await tester.tap(find.byTooltip('View profile photo'));
    await tester.pumpAndSettle();
    expect(find.text('Profile photo'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Close photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.fullscreen));
    await tester.pumpAndSettle();
    expect(find.text('Cover photo'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Close photo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
