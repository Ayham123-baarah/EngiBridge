import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/design_system/widgets/engi_auth_backdrop.dart';
import 'package:engibridge/screens/auth_screen.dart';

void main() {
  testWidgets('auth card fades between modes and preserves email, not password', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: const AuthScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(EngiAuthBackdrop), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Email address'), 'test@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret123');
    final create = find.text('New to EngiBridge? Create an account');
    await tester.ensureVisible(create);
    final card = find.byKey(const ValueKey('auth-floating-card'));
    final width = tester.getSize(card).width;
    await tester.tap(create);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final fade = tester.widget<Opacity>(find.byKey(const ValueKey('auth-form-transition')));
    expect(fade.opacity, greaterThanOrEqualTo(.72));
    expect(tester.getSize(card).width, closeTo(width, .01));
    await tester.pumpAndSettle();
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
    final password = find.widgetWithText(TextFormField, 'Password');
    final editable = tester.widget<EditableText>(find.descendant(
      of: password, matching: find.byType(EditableText)));
    expect(editable.controller.text, isEmpty);
    expect(find.widgetWithText(TextFormField, 'Confirm password'), findsOneWidget);
    expect(find.text('0 of 3 requirements met'), findsOneWidget);
    expect(tester.getTopLeft(find.text('0 of 3 requirements met')).dy,
      greaterThan(tester.getBottomLeft(find.widgetWithText(TextFormField, 'Confirm password')).dy));
    expect(find.text('Enter your password'), findsNothing);
    await tester.enterText(password, 'hello1234');
    await tester.pumpAndSettle();
    expect(find.text('3 of 3 requirements met'), findsOneWidget);
    final back = find.text('Already have an account? Sign in');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Confirm password'), findsNothing);
    expect(find.text('test@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small screens scroll and reduced motion changes mode immediately', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light,
      home: const MediaQuery(data: MediaQueryData(size: Size(360, 640), disableAnimations: true),
        child: AuthScreen())));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('auth-floating-card'));
    final sizeAnimation = find.ancestor(of: card, matching: find.byType(AnimatedSize));
    expect(card, findsOneWidget);
    expect(sizeAnimation, findsNothing);
    final switcher = find.text('New to EngiBridge? Create an account');
    await tester.ensureVisible(switcher);
    await tester.tap(switcher);
    await tester.pump();
    expect(find.widgetWithText(TextFormField, 'Display name'), findsOneWidget);
    expect(sizeAnimation, findsNothing);
    final submit = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('validation stays inside a bounded card and resets on mode change', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 620));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: const AuthScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New to EngiBridge? Create an account'));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('auth-floating-card'));
    final scroll = find.byKey(const ValueKey('auth-card-scroll'));
    final confirm = find.widgetWithText(TextFormField, 'Confirm password');
    expect(find.text('Enter a valid email address'), findsNothing);
    await tester.ensureVisible(confirm);
    await tester.enterText(confirm, 'different123');
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsNothing);
    final toggle = find.byTooltip('Show confirmation');
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final confirmed = tester.widget<EditableText>(find.descendant(of: confirm, matching: find.byType(EditableText)));
    expect(confirmed.obscureText, isFalse);
    final submit = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(tester.getRect(card).top, greaterThanOrEqualTo(0));
    expect(tester.getRect(card).bottom, lessThanOrEqualTo(620));
    final scrollable = tester.state<ScrollableState>(find.descendant(of: scroll, matching: find.byType(Scrollable)).first);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));
    final back = find.text('Already have an account? Sign in');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsNothing);
    expect(find.text('Passwords do not match'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
