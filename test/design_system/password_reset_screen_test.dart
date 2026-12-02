import 'dart:convert';

import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/screens/password_reset_screen.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('recovery submits a six-digit code including leading zero and returns success', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 730));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final paths = <String>[];
    final session = AuthSession(api: AuthApi(client: MockClient((request) async {
      paths.add(request.url.path);
      expect(request.headers['Authorization'], isNull);
      if (request.url.path == '/auth/password-reset/request') {
        expect(jsonDecode(request.body), {'email': 'student@example.com'});
        return http.Response('{"verificationId":"recovery-id"}', 200);
      }
      expect(request.url.path, '/auth/password-reset/complete');
      expect(jsonDecode(request.body), {
        'verificationId': 'recovery-id', 'code': '012345', 'newPassword': 'Changed123',
      });
      return http.Response('{"reset":true}', 200);
    })));
    addTearDown(session.dispose);
    String? returnedEmail;
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: Scaffold(
      body: Builder(builder: (context) => TextButton(
        onPressed: () async {
          returnedEmail = await Navigator.of(context).push<String>(MaterialPageRoute(
            builder: (_) => PasswordResetScreen(session: session, initialEmail: 'student@example.com'),
          ));
        },
        child: const Text('Open recovery'),
      )),
    )));
    await tester.tap(find.text('Open recovery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();
    expect(find.text('Create a new password'), findsOneWidget);
    expect(find.textContaining('Resend in'), findsOneWidget);
    final code = find.byKey(const ValueKey('reset-code'));
    await tester.enterText(code, '012345');
    await tester.enterText(find.byKey(const ValueKey('reset-password')), 'Changed123');
    await tester.enterText(find.byKey(const ValueKey('reset-confirm')), 'Changed123');
    await tester.ensureVisible(find.text('Reset password'));
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();
    expect(find.text('Password reset successfully'), findsOneWidget);
    expect(paths, ['/auth/password-reset/request', '/auth/password-reset/complete']);
    await tester.tap(find.text('Back to sign in'));
    await tester.pumpAndSettle();
    expect(returnedEmail, 'student@example.com');
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid reset inputs never call the completion endpoint', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var calls = 0;
    final session = AuthSession(api: AuthApi(client: MockClient((request) async {
      calls++;
      expect(request.url.path, '/auth/password-reset/request');
      return http.Response('{"verificationId":"recovery-id"}', 200);
    })));
    addTearDown(session.dispose);
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light,
      home: PasswordResetScreen(session: session)));
    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(calls, 0);
    await tester.enterText(find.byKey(const ValueKey('reset-email')), 'student@example.com');
    await tester.ensureVisible(find.text('Send reset code'));
    await tester.tap(find.text('Send reset code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('reset-code')), '123');
    await tester.enterText(find.byKey(const ValueKey('reset-password')), 'Changed123');
    await tester.enterText(find.byKey(const ValueKey('reset-confirm')), 'Different456');
    await tester.ensureVisible(find.text('Reset password'));
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the six-digit code'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(calls, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
