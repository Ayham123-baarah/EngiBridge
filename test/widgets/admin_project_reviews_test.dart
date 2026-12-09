import 'package:engibridge/screens/admin_project_reviews.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ReviewSession extends AuthSession {
  String status = 'PENDING';
  int pendingRequests = 0;
  Map<String, dynamic>? reviewBody;

  @override
  AuthUser? get user => const AuthUser(id: 'admin', name: 'Moderator',
    email: 'admin@example.com', role: 'ADMIN');

  Map<String, dynamic> get project => {
    'id': 'p1', 'title': 'Echo Vision', 'type': 'GRADUATION',
    'status': status, 'revision': 1,
    'owner': {'id': 'member', 'name': 'Engineer'},
    'category': {'id': 1, 'name': 'AI with Hardware'},
    '_count': {'components': 0, 'media': 0, 'resources': 0},
    'components': [], 'media': [], 'resources': [],
  };

  @override
  Future<Map<String, dynamic>> authorizedRequest(String method, String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse(path);
    if (method == 'PATCH') {
      expect(uri.path, '/administration/projects/p1/review');
      reviewBody = body;
      status = body!['status'] as String;
      return project;
    }
    if (uri.path == '/administration/projects') {
      final filter = uri.queryParameters['status'];
      if (filter == 'PENDING') pendingRequests++;
      return {'items': filter == status ? [project] : [], 'hasMore': false};
    }
    expect(uri.path, '/administration/projects/p1');
    return project;
  }
}

void main() {
  for (final approve in [true, false]) {
    testWidgets('moderation refreshes the pending queue after ${approve ? 'approval' : 'rejection'}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = _ReviewSession();
      addTearDown(session.dispose);
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: SingleChildScrollView(child: AdminProjectReviews(session: session)),
      )));
      await tester.pumpAndSettle();
      expect(find.text('Echo Vision'), findsOneWidget);
      expect(session.pendingRequests, 1);
      await tester.tap(find.text('Echo Vision'));
      await tester.pumpAndSettle();
      final action = find.text(approve ? 'Approve & publish' : 'Reject project');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      if (!approve) {
        await tester.enterText(find.byType(TextField), 'Missing documentation');
        await tester.pumpAndSettle();
      }
      await tester.tap(find.widgetWithText(FilledButton, approve ? 'Approve' : 'Reject'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(session.pendingRequests, 2);
      expect(session.reviewBody!['revision'], 1);
      if (!approve) {
        expect(session.reviewBody!['rejectionReason'], 'Missing documentation');
      }
      expect(find.text('Echo Vision'), findsNothing);
      expect(find.text('0 projects on this page'), findsOneWidget);
      await tester.tap(find.text(approve ? 'Published' : 'Rejected'));
      await tester.pumpAndSettle();
      expect(find.text('Echo Vision'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
