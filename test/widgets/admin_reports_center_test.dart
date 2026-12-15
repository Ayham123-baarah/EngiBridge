import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/admin_community_reports.dart';
import 'package:engibridge/services/community_repository.dart';
import 'package:engibridge/services/messaging_repository.dart';

class _Content extends CommunityRepository {
  String? lastScope;
  bool dismissed = false;
  @override
  Future<Map<String,dynamic>> reportPage({required String scope, bool resolved = false, int page = 1}) async {
    lastScope = scope;
    return {
      'pendingCounts': {'projects': dismissed ? 0 : 1, 'community': 1, 'marketplace': 1},
      'hasMore': false,
      'items': [
        if (scope == 'projects' && dismissed == resolved)
          {'id':'project-report','targetKind':'PROJECT','reason':'SPAM','reporterName':'Reporter',
            'target':{'body':'Project title','author':{'name':'Engineer'}},'resolution':resolved ? 'DISMISS' : null},
        if (scope == 'marketplace' && !resolved)
          {'id':'listing-report','targetKind':'LISTING','reason':'FRAUD','reporterName':'Buyer',
            'target':{'body':'Motor listing','author':{'name':'Seller'}}},
        if (scope == 'community' && !resolved)
          {'id':'post-report','targetKind':'POST','reason':'SPAM','reporterName':'Reporter',
            'target':{'body':'Community post body','author':{'name':'Student'}}},
      ],
    };
  }
  @override
  Future<void> resolveReport(String id, String action) async {
    expect(id,'project-report');
    expect(action,'DISMISS');
    dismissed = true;
  }
}
class _Chat extends MessagingRepository {
  @override
  Future<Map<String,dynamic>> reportPage({bool resolved = false, int page = 1}) async =>
    {'pendingCount':0,'hasMore':false,'items':[]};
}

void main() {
  testWidgets('reports are separated by section and dismissed reports enter history', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _Content();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: AdminReportsCenter(contentRepository:repo,chatRepository:_Chat())))));
    await tester.pumpAndSettle();
    expect(find.text('Project title'),findsOneWidget);
    expect(find.text('Community post body'),findsNothing);
    await tester.tap(find.text('Community reports (1)'));
    await tester.pumpAndSettle();
    expect(repo.lastScope,'community');
    expect(find.text('Project title'),findsNothing);
    expect(find.text('Community post body'),findsOneWidget);
    await tester.tap(find.text('Marketplace reports (1)'));
    await tester.pumpAndSettle();
    expect(repo.lastScope,'marketplace');
    expect(find.text('Motor listing'),findsOneWidget);
    expect(find.text('Community post body'),findsNothing);
    await tester.tap(find.text('Project reports (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Project reports (0)'),findsOneWidget);
    expect(find.text('Project title'),findsNothing);
    await tester.tap(find.text('Resolved'));
    await tester.pumpAndSettle();
    expect(find.text('Project title'),findsOneWidget);
    expect(find.text('Hide content'),findsNothing);
  });
}
