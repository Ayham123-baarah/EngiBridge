import 'dart:async';
import 'dart:convert';

import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/models/advisor_result.dart';
import 'package:engibridge/screens/ai_tools_screen.dart';
import 'package:engibridge/screens/project_planner_screen.dart';
import 'package:engibridge/services/planner_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'advisor_test.dart' as advisor;

Map<String, dynamic> fixture({bool arabic = false, bool software = false}) => {
  'title': arabic ? 'إنذار المياه' : 'Water alarm',
  'language': arabic ? 'ar' : 'en',
  'estimatedWeeks': 6,
  'objective': arabic ? 'اكتشاف تسرب' : 'Detect a leak',
  'deliverable': 'Alarm prototype',
  'approach': 'Sample the input',
  'mode': software ? 'SOFTWARE' : 'MIXED',
  'difficulty': 'BEGINNER',
  'timeline': [
    for (final i in [1, 4])
      {
        'phase': 'Stage $i',
        'startWeek': i,
        'endWeek': i + 2,
        'objective': 'Goal $i',
        'tasks': ['Task $i'],
        'deliverable': 'Demo $i',
      },
  ],
  'team': [
    {'role': 'Developer', 'responsibility': 'Implement alarm'},
    {'role': 'Tester', 'responsibility': 'Check readings'},
  ],
  'software': ['Python'],
  'tools': ['IDE'],
  'skills': ['Calibration'],
  'tests': [
    {'procedure': 'Trigger leak', 'acceptance': 'Alarm within one second'},
  ],
  'risks': [
    {'risk': 'Noise', 'mitigation': 'Filter readings'},
  ],
  'components': [
    if (!software) ...[
      {
        'type': 'Sensor',
        'purpose': 'Read input',
        'specification': 'Digital',
        'quantity': 3,
        'essential': true,
        'status': 'EXACT',
        'packSize': 1,
        'purchaseUnits': 3,
        'product': {
          'kind': 'CATALOG',
          'id': 'part-21',
          'name': 'Sensor',
          'priceNis': '0.10',
        },
        'reason': null,
        'subtotalNis': '0.30',
      },
      {
        'type': 'Buzzer',
        'purpose': 'Signal',
        'specification': 'Active',
        'quantity': 1,
        'essential': true,
        'status': 'NONE',
        'product': null,
        'reason': 'MISSING',
        'subtotalNis': null,
      },
      {
        'type': 'LED',
        'purpose': 'Light',
        'specification': 'Red',
        'quantity': 2,
        'essential': false,
        'status': 'POSSIBLE',
        'packSize': 1,
        'purchaseUnits': 2,
        'product': {
          'kind': 'MARKETPLACE',
          'name': 'Red LED',
          'id': 'offer-2',
          'priceNis': '2.00',
          'quantityAvailable': 1,
        },
        'reason': 'INSUFFICIENT_STOCK',
        'subtotalNis': null,
      },
    ],
  ],
  'cost': {
    'complete': false,
    'budgetNis': '10.15',
    'subtotalNis': software ? null : '0.30',
    'remainingNis': software ? null : '9.85',
    'fitsBudget': null,
    'unresolved': [if (!software) 'Buzzer'],
  },
  'sources': [
    {'kind': 'PROJECT', 'name': 'Leak detector', 'id': 'proj-1'},
  ],
};

Future<void> show(
  WidgetTester tester,
  MockClientHandler handler, {
  bool arabic = false,
  Future<void> Function(AdvisorSource)? open,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = arabic
      ? const Size(340, 700)
      : const Size(1100, 900);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final session = await advisor.signedIn(handler);
  await tester.pumpWidget(
    MaterialApp(
      supportedLocales: const [Locale('en'), Locale('ar')],
      locale: Locale(arabic ? 'ar' : 'en'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: arabic ? EngiTheme.dark : EngiTheme.light,
      home: Scaffold(
        body: ProjectPlannerScreen(
          repository: PlannerRepository(session),
          onOpenSource: open,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String label) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final found = find.text(label).first;
  await tester.ensureVisible(found);
  await tester.pumpAndSettle();
  await tester.tap(found);
  await tester.pump();
}

Future<void> submit(WidgetTester tester, {bool arabic = false}) async {
  await advisor.enter(
    tester,
    'Project title',
    arabic ? 'إنذار المياه' : 'Water alarm',
  );
  await advisor.enter(tester, 'Project description', 'Monitor a pipe');
  await advisor.enter(tester, 'Engineering major', 'Computer engineering');
  await advisor.enter(
    tester,
    'Budget in NIS (optional)',
    arabic ? '١٠٫١٥' : '10.15',
  );
  await tap(tester, arabic ? 'أنشئ خطة المشروع' : 'Generate project plan');
}

void main() {
  testWidgets(
    'select and remove a possible pack with server pricing, no regeneration',
    (tester) async {
      final routes = <String>[];
      Map<String, dynamic> packed(bool included) {
        final result = fixture();
        result['components'] = [
          {
            'type': 'Jumper Wires',
            'purpose': 'Connect inputs',
            'specification': 'Male to male',
            'quantity': 10,
            'essential': true,
            'status': 'POSSIBLE',
            'product': {
              'kind': 'CATALOG',
              'id': 'wires',
              'name': 'Jumper Wires (10 pcs)',
              'priceNis': '5.00',
            },
            'packSize': 10,
            'purchaseUnits': 1,
            'reason': included ? null : 'VERIFY_SPECS',
            'subtotalNis': included ? '5.00' : null,
          },
        ];
        result['cost'] = {
          'complete': included,
          'budgetNis': '10.15',
          'subtotalNis': included ? '5.00' : null,
          'remainingNis': included ? '5.15' : null,
          'fitsBudget': null,
          'unresolved': [if (!included) 'Jumper Wires'],
        };
        return result;
      }

      await show(tester, (req) async {
        routes.add(req.url.path);
        if (routes.length == 1) return advisor.response(packed(false));
        final body = jsonDecode(req.body);
        expect(body['components'][0]['product'], {
          'kind': 'CATALOG',
          'name': 'Jumper Wires (10 pcs)',
          'id': 'wires',
          'include': routes.length == 2,
        });
        expect(req.body, isNot(contains('packSize')));
        expect(req.body, isNot(contains('priceNis')));
        return advisor.response(packed(routes.length == 2));
      });
      await submit(tester);
      await tester.pumpAndSettle();
      expect(find.text('Packs needed'), findsOneWidget);
      expect(find.text('Price per pack'), findsOneWidget);
      expect(find.text('Partial estimate'), findsOneWidget);
      await tap(tester, 'Include in provisional estimate');
      await tester.pumpAndSettle();
      expect(find.text('Provisional estimate'), findsOneWidget);
      expect(find.textContaining('5.15'), findsOneWidget);
      expect(find.textContaining('fit the budget'), findsNothing);
      await tap(tester, 'Include in provisional estimate');
      await tester.pumpAndSettle();
      expect(find.text('Partial estimate'), findsOneWidget);
      expect(routes, [
        '/ai/planner',
        '/ai/planner/estimate',
        '/ai/planner/estimate',
      ]);
    },
  );
  testWidgets('unclear packaging is excluded and cannot be selected', (
    tester,
  ) async {
    final data = fixture();
    data['components'][2].addAll(<String, dynamic>{
      'reason': 'UNKNOWN_PACK',
      'essential': true,
      'packSize': null,
      'purchaseUnits': null,
    });
    data['cost']['unresolved'] = ['Buzzer', 'LED'];
    await show(tester, (req) async => advisor.response(data));
    await submit(tester);
    await tester.pumpAndSettle();
    expect(find.text('Pack size unclear. Price excluded.'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
  });
  testWidgets('manual entry from tools validates required fields', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AiToolsScreen()));
    await tap(tester, 'Project Planner');
    expect(find.byType(ProjectPlannerScreen), findsOneWidget);
    await advisor.enter(tester, 'Team size', '11');
    await tap(tester, 'Generate project plan');
    expect(find.text('Enter a project title.'), findsOneWidget);
    expect(find.text('Describe what you want to build.'), findsOneWidget);
    expect(find.text('Enter 1 to 10 people.'), findsOneWidget);
  });

  testWidgets(
    'each Advisor idea can prefill a plan, then go back without another request',
    (tester) async {
      final requests = <http.Request>[];
      await advisor.screen(tester, (req) async {
        requests.add(req);
        return req.url.path == '/ai/advisor'
            ? advisor.response(advisor.fixture())
            : advisor.response({'code': 'AI_DISABLED'}, 503);
      });
      await advisor.enter(tester, 'Budget in NIS (optional)', '150.25');
      await advisor.enter(tester, 'Skills (optional)', 'Python, Dart');
      await advisor.enter(tester, 'Other constraints (optional)', 'Lab only');
      await advisor.enter(tester, 'Team size', '3');
      await advisor.submit(tester);
      await tester.pumpAndSettle();
      expect(find.text('Plan this project'), findsNWidgets(3));
      await tap(tester, 'Plan this project');
      await tester.pumpAndSettle();
      expect(find.text('Sensor project 1'), findsOneWidget);
      expect(find.text('Monitor water 1'), findsOneWidget);
      expect(find.text('Python, Dart'), findsOneWidget);
      expect(find.text('Areas of interest'), findsNothing);
      await tap(tester, 'Generate project plan');
      await tester.pumpAndSettle();
      expect(jsonDecode(requests.last.body), {
        'title': 'Sensor project 1',
        'description': 'Monitor water 1',
        'major': 'Computer Engineering',
        'skills': ['Python', 'Dart'],
        'teamSize': 3,
        'durationWeeks': 6,
        'language': 'en',
        'constraints': 'Lab only',
        'experienceLevel': 'BEGINNER',
        'budgetNis': 150.25,
      });
      await tap(tester, 'Back to project ideas');
      await tester.pumpAndSettle();
      expect(find.text('Sensor project 3'), findsOneWidget);
      expect(requests.map((r) => r.url.path), ['/ai/advisor', '/ai/planner']);
    },
  );

  testWidgets(
    'one authenticated request, roadmap, components, partial costs, all source kinds and edit',
    (tester) async {
      final pending = Completer<http.Response>();
      final requests = <http.Request>[];
      final opened = <String>[];
      await show(
        tester,
        (req) {
          requests.add(req);
          return pending.future;
        },
        open: (s) async {
          opened.add(s.id);
        },
      );
      await submit(tester);
      await tester.pump(const Duration(seconds: 66));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Generate project plan'), findsNothing);
      expect(requests.single.url.path, '/ai/planner');
      expect(requests.single.headers['Authorization'], 'Bearer test-only');
      pending.complete(advisor.response(fixture()));
      await tester.pumpAndSettle();
      for (final text in [
        'Detect a leak',
        'Stage 1',
        'Exact record match',
        'No matching record found',
        'Insufficient listing quantity.',
        'Partial estimate',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.textContaining('0.30'), findsNWidgets(2));
      expect(find.textContaining('9.85'), findsOneWidget);
      expect(find.textContaining('fit the budget'), findsNothing);
      for (final entry in {
        'Weekly timeline': '• Task 1',
        'Team responsibilities': 'Implement alarm',
        'Technical requirements': 'Calibration',
        'Testing and acceptance criteria': 'Alarm within one second',
        'Risks and mitigations': 'Filter readings',
      }.entries) {
        await tap(tester, entry.key);
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
      }
      for (final name in ['Sensor', 'Red LED', 'Leak detector']) {
        final tile = find.widgetWithText(ListTile, name);
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }
      expect(opened, ['part-21', 'offer-2', 'proj-1']);
      await tap(tester, 'Edit planning inputs');
      await tester.pumpAndSettle();
      expect(find.text('Monitor a pipe'), findsOneWidget);
      expect(requests, hasLength(1));
    },
  );

  testWidgets(
    'narrow dark Arabic planner uses localized numbers and RTL results',
    (tester) async {
      late Map<String, dynamic> body;
      await show(tester, (req) async {
        body = jsonDecode(utf8.decode(req.bodyBytes));
        return advisor.response(fixture(arabic: true));
      }, arabic: true);
      await submit(tester, arabic: true);
      await tester.pumpAndSettle();
      expect(body['language'], 'ar');
      expect(body['budgetNis'], 10.15);
      expect(
        tester.widget<Text>(find.text('اكتشاف تسرب')).textDirection,
        TextDirection.rtl,
      );
      expect(find.text('تقدير جزئي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (status, code, label) in [
    (503, 'AI_DISABLED', 'disabled on this server'),
    (503, 'AI_UNAVAILABLE', 'Planner unavailable'),
    (504, 'AI_TIMEOUT', 'timed out'),
    (429, 'AI_RATE_LIMITED', 'Too many requests'),
    (403, 'AUTH', 'verified account'),
    (502, 'AI_INVALID_RESPONSE', 'Incomplete project plan'),
    (200, 'invalid', 'Incomplete project plan'),
    (0, 'network', 'Check your connection'),
  ]) {
    testWidgets('preserves input after $code and supports explicit retry', (
      tester,
    ) async {
      var attempts = 0;
      await show(tester, (req) async {
        if (++attempts > 1) return advisor.response(fixture(software: true));
        if (status == 0) throw http.ClientException('private');
        return advisor.response(
          status == 200
              ? (fixture()..['cost']['complete'] = true)
              : {'message': 'private', 'code': code},
          status,
        );
      });
      await submit(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining(label), findsOneWidget);
      expect(find.textContaining('private'), findsNothing);
      expect(find.text('Monitor a pipe'), findsOneWidget);
      expect(attempts, 1);
      await tap(tester, 'Generate project plan');
      await tester.pumpAndSettle();
      expect(find.text('No hardware components required.'), findsOneWidget);
      expect(attempts, 2);
    });
  }
}
