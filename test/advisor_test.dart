import 'dart:async';
import 'dart:convert';

import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/models/advisor_result.dart';
import 'package:engibridge/screens/ai_project_advisor_screen.dart';
import 'package:engibridge/services/advisor_repository.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> fixture({bool arabic = false, bool cited = true}) => {
  'language': arabic ? 'ar' : 'en',
  'grounded': cited,
  'groundingStatus': cited ? 'VERIFIED_REFERENCES' : 'NO_MATCHES',
  'ideas': [
    for (final n in [1, 2, 3])
      {
        'title': arabic ? 'مشروع رقم $n' : 'Sensor project $n',
        'summary': arabic ? 'مراقبة المياه $n' : 'Monitor water $n',
        'fit': arabic ? 'يناسب الفريق' : 'Fits the team',
        'difficulty': 'BEGINNER',
        'estimatedWeeks': 4,
        'requiredSkills': ['Python'],
        'componentTypes': <String>[],
        'challenges': [arabic ? 'التوصيل' : 'Wiring'],
        'risks': [arabic ? 'الضوضاء' : 'Noise'],
        'sources': [
          if (cited && n == 1) ...[
            <String, dynamic>{
              'kind': 'CATALOG',
              'id': 'part-21.rev A',
              'name': 'Water sensor',
              'priceNis': null,
            },
            {
              'kind': 'MARKETPLACE',
              'id': 'offer-2',
              'name': 'Water module',
              'priceNis': '11.25',
              'quantityAvailable': 2,
            },
            {'kind': 'PROJECT', 'id': 'ref-1', 'name': 'Tank gauge'},
          ],
        ],
      },
  ],
};

http.Response response(Object json, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(json)), status);

Future<AuthSession> signedIn(MockClientHandler handler) async {
  FlutterSecureStorage.setMockInitialValues({});
  final api = AuthApi(
    client: MockClient((request) async {
      if (request.url.path == '/auth/login') {
        return response({
          'accessToken': 'test-only',
          'user': {
            'id': 'user1',
            'name': 'Demo',
            'email': 'test@example.org',
            'role': 'USER',
          },
        });
      }
      return handler(request);
    }),
  );
  addTearDown(api.close);
  final session = AuthSession(api: api);
  await session.login('test@example.org', 'fake', rememberMe: false);
  return session;
}

Future<void> screen(
  WidgetTester tester,
  MockClientHandler handler, {
  bool arabic = false,
  Future<void> Function(AdvisorSource)? open,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = arabic
      ? const Size(340, 700)
      : const Size(1100, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final session = await signedIn(handler);
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(arabic ? 'ar' : 'en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: arabic ? EngiTheme.dark : EngiTheme.light,
      home: Scaffold(
        body: AiProjectAdvisorScreen(
          repository: AdvisorRepository(session),
          onOpenSource: open,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String field, String value) async {
  final input = find.byKey(ValueKey(field));
  await tester.ensureVisible(input);
  await tester.enterText(input, value);
}

Future<void> submit(
  WidgetTester tester, {
  bool arabic = false,
  bool fill = true,
}) async {
  if (fill) {
    await enter(
      tester,
      'Engineering major',
      arabic ? 'هندسة الحاسوب' : 'Computer Engineering',
    );
    await enter(
      tester,
      'Areas of interest',
      arabic ? 'مياه، حساسات' : 'Water, Sensors',
    );
  }
  final button = find.text(arabic ? 'اقترح مشاريع' : 'Suggest projects');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pump();
}

void main() {
  testWidgets(
    'both AI tools get the longer deadline and late results are ignored',
    (tester) async {
      final pending = Completer<http.Response>();
      final api = AuthApi(client: MockClient((request) => pending.future));
      addTearDown(api.close);
      final ordinary = expectLater(
        api.request('GET', '/catalog/components'),
        throwsA(isA<AuthApiException>().having((e) => e.code, 'code', isNull)),
      );
      final ai = [
        for (final route in ['/ai/advisor', '/ai/planner'])
          expectLater(
            api.request('POST', route),
            throwsA(
              isA<AuthApiException>().having(
                (e) => e.code,
                'code',
                'AI_TIMEOUT',
              ),
            ),
          ),
      ];
      await tester.pump(const Duration(seconds: 16));
      await ordinary;
      await tester.pump(const Duration(seconds: 120));
      await Future.wait(ai);
      pending.complete(response(fixture()));
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'one authenticated submission, bounded form, live loading, references and edit',
    (tester) async {
      final pending = Completer<http.Response>();
      final requests = <http.Request>[];
      AdvisorSource? opened;
      await screen(
        tester,
        (request) {
          requests.add(request);
          return pending.future;
        },
        open: (s) async {
          opened = s;
        },
      );
      await enter(tester, 'Duration in weeks', '53');
      await submit(tester, fill: false);
      expect(requests, isEmpty);
      expect(find.text('Enter 1 to 52 weeks.'), findsOneWidget);
      await enter(tester, 'Duration in weeks', '6');
      await enter(tester, 'Budget in NIS (optional)', '0');
      await submit(tester);
      await tester.pump(const Duration(seconds: 65));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Suggest projects'), findsNothing);
      expect(requests.single.method, 'POST');
      expect(requests.single.url.path, '/ai/advisor');
      expect(requests.single.headers['Authorization'], 'Bearer test-only');
      expect(jsonDecode(requests.single.body), {
        'major': 'Computer Engineering',
        'interests': ['Water', 'Sensors'],
        'durationWeeks': 6,
        'teamSize': 2,
        'budgetNis': 0,
        'language': 'en',
        'experienceLevel': 'BEGINNER',
      });
      pending.complete(response(fixture()));
      await tester.pumpAndSettle();
      expect(find.text('Sensor project 3'), findsOneWidget);
      expect(find.textContaining('Price unknown'), findsOneWidget);
      expect(find.textContaining('11.25 NIS'), findsOneWidget);
      final reference = find.text('Water module');
      await tester.ensureVisible(reference);
      await tester.pumpAndSettle();
      await tester.tap(reference);
      expect(opened?.id, 'offer-2');
      final edit = find.text('Edit preferences');
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Computer Engineering'), findsOneWidget);
      expect(requests, hasLength(1));
    },
  );

  testWidgets(
    'narrow Arabic RTL form, localized numerals and ungrounded result',
    (tester) async {
      late Map<String, dynamic> body;
      await screen(tester, (request) async {
        body = jsonDecode(utf8.decode(request.bodyBytes));
        return response(fixture(arabic: true, cited: false));
      }, arabic: true);
      await enter(tester, 'Budget in NIS (optional)', '١٥٠٫٥');
      await enter(tester, 'Team size', '٣');
      await submit(tester, arabic: true);
      await tester.pumpAndSettle();
      expect(body['language'], 'ar');
      expect(body['interests'], ['مياه', 'حساسات']);
      expect(body['budgetNis'], 150.5);
      expect(body['teamSize'], 3);
      expect(find.textContaining('لم نعثر على سجلات'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('مشروع رقم 3')).textDirection,
        TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final (status, code, expected) in [
    (504, 'AI_TIMEOUT', 'timed out'),
    (503, 'AI_DISABLED', 'disabled on this server'),
    (503, 'AI_UNAVAILABLE', 'Advisor unavailable'),
    (429, 'AI_RATE_LIMITED', 'Too many requests'),
    (502, 'AI_INVALID_RESPONSE', 'Incomplete recommendations'),
    (200, 'empty', 'No ideas returned'),
  ]) {
    testWidgets('shows $code without retries or raw messages', (tester) async {
      int count = 0;
      await screen(tester, (request) async {
        count++;
        return response(
          status == 200
              ? (fixture(cited: false)..['ideas'] = [])
              : {'message': 'private', 'code': code},
          status,
        );
      });
      await submit(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining(expected), findsOneWidget);
      expect(find.text('Computer Engineering'), findsOneWidget);
      expect(find.textContaining('private'), findsNothing);
      expect(count, 1);
    });
  }

  test(
    'reject inconsistent references, languages, durations and partial results',
    () {
      for (final invalid in [
        fixture()..['grounded'] = false,
        fixture()..['language'] = 'ar',
        fixture()..['ideas'].removeLast(),
        fixture()..['ideas'][0]['estimatedWeeks'] = 7,
        fixture()..['ideas'][0]['sources'][0]['quantityAvailable'] = 3,
      ]) {
        expect(
          () => AdvisorResult.fromJson(invalid, 'en', 6),
          throwsFormatException,
        );
      }
      expect(
        AdvisorResult.fromJson(
          fixture(cited: false)..['groundingStatus'] = 'CONTEXT_ONLY',
          'en',
          6,
        ).grounding,
        Grounding.contextOnly,
      );
    },
  );
}
