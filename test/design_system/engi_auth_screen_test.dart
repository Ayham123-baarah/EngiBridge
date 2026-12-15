import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/design_system/widgets/engi_auth_backdrop.dart';
import 'package:engibridge/screens/auth_screen.dart';

void main() {
  testWidgets('desktop signup pairs identity inputs and preserves card bounds', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 730));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: const AuthScreen()));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('auth-floating-card'));
    final originalCard = tester.getRect(card);
    final email = find.byKey(const ValueKey('auth-email'));
    final loginWidth = tester.getSize(email).width;
    final policy = find.text('Privacy Policy');
    final loginFooter = tester.getRect(policy).bottom;
    expect(originalCard.bottom - loginFooter, lessThan(48));
    await tester.tap(find.text('New to EngiBridge? Create an account'));
    await tester.pumpAndSettle();
    final name = tester.getRect(find.byKey(const ValueKey('auth-name')));
    final username = tester.getRect(find.byKey(const ValueKey('auth-username')));
    expect(name.top, closeTo(username.top, 1));
    expect(name.right, lessThan(username.left));
    expect(tester.getSize(email).width, greaterThan(loginWidth * .94));
    expect(tester.getRect(policy).bottom, closeTo(loginFooter, 24));
    expect(tester.getRect(card), originalCard);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signup requires policy acknowledgement', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: const AuthScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New to EngiBridge? Create an account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('auth-name')), 'Student');
    await tester.enterText(find.byKey(const ValueKey('auth-email')), 's@example.com');
    await tester.enterText(find.byKey(const ValueKey('auth-password')), 'Example123');
    await tester.enterText(find.byKey(const ValueKey('auth-confirm')), 'Example123');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Accept the terms and privacy policy to continue.'), findsOneWidget);
  });

  testWidgets('login validation stays visible without scrolling or moving controls', (tester) async {
    for (final size in [const Size(1440, 730), const Size(360, 640)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(size),
        theme: EngiTheme.light,
        home: const AuthScreen(),
      ));
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey('auth-floating-card'));
      final submit = find.widgetWithText(FilledButton, 'Sign in');
      final link = find.text('New to EngiBridge? Create an account');
      final initialRect = tester.getRect(card);
      final initialButton = tester.getRect(submit);
      final initialLink = tester.getRect(link);
      expect(find.byKey(const ValueKey('auth-card-scroll')), findsNothing);
      expect(find.descendant(of: card, matching: find.byType(SingleChildScrollView)), findsNothing);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email or username'), findsOneWidget);
      expect(find.text('Enter your password'), findsWidgets);
      expect(tester.getRect(card), initialRect);
      expect(tester.getRect(submit), initialButton);
      expect(tester.getRect(link), initialLink);
      expect(submit.hitTestable(), findsOneWidget);
      expect(link.hitTestable(), findsOneWidget);
      expect(tester.getRect(link).bottom, lessThanOrEqualTo(initialRect.bottom));
      await tester.enterText(find.byKey(const ValueKey('auth-email')), 'valid@example.com');
      await tester.enterText(find.byKey(const ValueKey('auth-password')), 'abc');
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email or username'), findsNothing);
      expect(find.descendant(of: card, matching: find.byType(SingleChildScrollView)), findsNothing);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('auth card flips in 3D and preserves email, not password', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: const AuthScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(EngiAuthBackdrop), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('auth-email')), 'test@example.com');
    await tester.enterText(find.byKey(const ValueKey('auth-password')), 'secret123');
    final create = find.text('New to EngiBridge? Create an account');
    await tester.ensureVisible(create);
    final card = find.byKey(const ValueKey('auth-floating-card'));
    final initialSize = tester.getSize(card);
    await tester.tap(create);
    await tester.pump();
    final flip = find.byKey(const ValueKey('auth-card-flip'));
    expect(flip, findsOneWidget);
    expect(find.ancestor(of: card, matching: flip), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    final outgoing = tester.widget<Transform>(flip).transform;
    expect(outgoing.entry(0, 2).abs(), greaterThan(0));
    expect(find.byKey(const ValueKey('auth-name')), findsNothing);
    expect(tester.getSize(card), initialSize);
    await tester.pump(const Duration(milliseconds: 110));
    final midpoint = tester.widget<Transform>(flip).transform;
    expect(midpoint.entry(0, 0), greaterThan(.15));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('auth-name')), findsOneWidget);
    final incoming = tester.widget<Transform>(flip).transform;
    expect(outgoing.entry(0, 2) * incoming.entry(0, 2), lessThan(0));
    expect(tester.getSize(card), initialSize);
    await tester.pumpAndSettle();
    expect(tester.widget<Transform>(flip).transform.entry(0, 0), closeTo(1, .001));
    expect(tester.getSize(card), initialSize);
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
    final password = find.byKey(const ValueKey('auth-password'));
    final editable = tester.widget<EditableText>(find.descendant(
      of: password, matching: find.byType(EditableText)));
    expect(editable.controller.text, isEmpty);
    expect(find.byKey(const ValueKey('auth-confirm')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-username')), findsOneWidget);
    final hint = find.byKey(const ValueKey('auth-password-hint'));
    expect(hint, findsNothing);
    expect(find.text('Join the engineering community.'), findsNothing);
    await tester.enterText(password, 'abc');
    await tester.pumpAndSettle();
    expect(find.text('8–128 characters'), findsOneWidget);
    expect(tester.getTopLeft(hint).dy,
      greaterThan(tester.getBottomLeft(find.byKey(const ValueKey('auth-confirm'))).dy));
    await tester.enterText(password, '');
    await tester.pumpAndSettle();
    expect(hint, findsNothing);
    expect(tester.widget<TextFormField>(password).controller!.text, isEmpty);
    await tester.enterText(password, 'hello1234');
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const ValueKey('auth-password-hint')), matching: find.byIcon(Icons.check_circle)), findsNWidgets(3));
    final back = find.text('Already have an account? Sign in');
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(tester.getSize(card), initialSize);
    expect(find.byKey(const ValueKey('auth-confirm')), findsNothing);
    expect(find.text('test@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small screens fit registration without scrolling and respect reduced motion', (tester) async {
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
    expect(find.byKey(const ValueKey('auth-name')), findsOneWidget);
    expect(sizeAnimation, findsNothing);
    expect(find.byKey(const ValueKey('auth-card-scroll')), findsNothing);
    final submit = find.widgetWithText(FilledButton, 'Create account');
    expect(submit.hitTestable(), findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Already have an account? Sign in').hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-card-scroll')), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('validation stays inside a bounded card and resets on mode change', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 620));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: const AuthScreen()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('New to EngiBridge? Create an account'));
    await tester.tap(find.text('New to EngiBridge? Create an account'));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('auth-floating-card'));
    final scroll = find.byKey(const ValueKey('auth-card-scroll'));
    expect(scroll, findsNothing);
    final confirm = find.byKey(const ValueKey('auth-confirm'));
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
    expect(scroll, findsNothing);
    final back = find.text('Already have an account? Sign in');
    final cardRect = tester.getRect(card);
    for (final target in [
      find.byKey(const ValueKey('auth-name')),
      find.byKey(const ValueKey('auth-email')),
      find.byKey(const ValueKey('auth-password')),
      confirm,
      submit,
      back,
    ]) {
      expect(target, findsOneWidget);
      final rect = tester.getRect(target);
      expect(rect.top, greaterThanOrEqualTo(cardRect.top));
      expect(rect.bottom, lessThanOrEqualTo(cardRect.bottom));
      expect(rect.left, greaterThanOrEqualTo(cardRect.left));
      expect(rect.right, lessThanOrEqualTo(cardRect.right));
    }
    expect(back.hitTestable(), findsOneWidget);
    expect(submit.hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-password-hint')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('auth-email')), 'valid@example.com');
    await tester.enterText(find.byKey(const ValueKey('auth-password')), 'different123');
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsNothing);
    expect(find.text('Passwords do not match'), findsNothing);
    expect(find.descendant(of: find.byKey(const ValueKey('auth-password-hint')), matching: find.byIcon(Icons.check_circle)), findsNWidgets(3));
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsNothing);
    expect(find.text('Passwords do not match'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
