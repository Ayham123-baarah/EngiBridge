import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/models/profile_identity.dart';
import 'package:engibridge/screens/public_profile_screen.dart';
import 'package:engibridge/screens/project_overview_sections.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';
import 'package:engibridge/services/profile_identity_repository.dart';

class _Session extends AuthSession {
  static const member = AuthUser(id: 'member', name: 'Engineer',
    email: 'test@example.com', role: 'USER');
  @override
  AuthUser? get user => member;
  @override
  bool get isAuthenticated => true;
}

class _VisitorSession extends _Session {
  _VisitorSession(this.number);
  final String? number;
  int contactRequests = 0;
  @override
  AuthUser? get user => const AuthUser(id: 'visitor', name: 'Visitor',
    email: 'visitor@example.com', role: 'USER');

  @override
  Future<Map<String, dynamic>> authorizedRequest(String method, String path, {
    Map<String, dynamic>? body,
  }) async {
    if (path == '/profiles/member/contact') {
      contactRequests++;
      return {'whatsappNumber': number};
    }
    return {'items': [], 'posts': 0, 'followers': 0, 'following': 0};
  }
}

const _initial = ProfileIdentity(id: 'member', name: 'Engineer', listings: [
  {'id': 'l1', 'title': 'Motor driver', 'priceIls': 50},
]);

const _updated = ProfileIdentity(id: 'member', name: 'Engineer', listings: [
  {'id': 'l1', 'title': 'Updated motor driver', 'priceIls': 55},
  {'id': 'l2', 'title': 'Arduino board', 'priceIls': 40},
]);

class _Profiles extends ProfileIdentityRepository {
  int calls = 0;
  final pending = Completer<ProfileIdentity>();
  @override
  Future<ProfileIdentity> view(String id) {
    expect(id, 'member');
    return ++calls == 1 ? Future.value(_initial) : pending.future;
  }
}

class _Projects extends HardwareProjectsRepository {
  int calls = 0;
  @override
  Future<HardwareProjectPage> ownerPublishedPage(String ownerId, {int page = 1}) async {
    calls++;
    return const HardwareProjectPage(items: [], hasMore: false);
  }
}

class _Resources extends HardwareProjectsRepository {
  int calls = 0;
  @override
  Future<Map<String, dynamic>> publicRequest(String path) async {
    if (++calls == 1) throw const AuthApiException('Temporary failure');
    return {'videos': [], 'resources': [
      {'id': 'r1', 'title': 'Project report', 'type': 'PDF'},
    ]};
  }
}

void main() {
  for (final shared in [false, true]) {
    testWidgets('public profile WhatsApp button follows contact availability: $shared', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _VisitorSession(shared ? '+970599123456' : null);
      addTearDown(session.dispose);
      await tester.pumpWidget(MaterialApp(home: PublicProfileScreen(
        userId: 'member', session:session, repository:_Profiles(),
        projectsRepository:_Projects(),
      )));
      await tester.pumpAndSettle();
      expect(find.text('Send message'), findsOneWidget);
      expect(find.text('Contact via WhatsApp'), shared ? findsOneWidget : findsNothing);
      expect(session.contactRequests, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('refresh updates real public profile listings without throwing or resetting tabs', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = _Session();
    addTearDown(session.dispose);
    final profiles = _Profiles();
    final projects = _Projects();
    await tester.pumpWidget(MaterialApp(home: PublicProfileScreen(
      userId: 'member', session: session, repository: profiles,
      projectsRepository: projects,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listings (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Motor driver'), findsOneWidget);
    final refreshButton = find.byWidgetPredicate((widget) =>
      widget is IconButton && widget.tooltip == 'Refresh published listings');
    await tester.tap(refreshButton);
    await tester.pump();
    expect(profiles.calls, 2);
    expect(find.text('Motor driver'), findsOneWidget);
    expect(tester.widget<IconButton>(refreshButton).onPressed, isNull);
    profiles.pending.complete(_updated);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Published listings (2)'), findsOneWidget);
    expect(find.text('Updated motor driver'), findsOneWidget);
    expect(find.text('Arduino board'), findsOneWidget);
    expect(find.textContaining('Could not refresh listings'), findsNothing);
    expect(projects.calls, 1);
    expect(tester.widget<IconButton>(refreshButton).onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('project resources retry does not return a Future from setState and tiles have Material', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _Resources();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: ProjectOverviewSections(repository: repository, projectId: 'project',
        mine: false, section: 'resources'),
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry loading resources'));
    await tester.pumpAndSettle();
    expect(repository.calls, 2);
    final tile = find.widgetWithText(ListTile, 'Project report');
    expect(tile, findsOneWidget);
    expect(find.ancestor(of: tile, matching: find.byWidgetPredicate(
      (w) => w is Material && w.type == MaterialType.transparency)), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
