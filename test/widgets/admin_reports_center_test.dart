import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/admin_community_reports.dart';
import 'package:engibridge/services/community_repository.dart';
import 'package:engibridge/services/messaging_repository.dart';

class _Content extends CommunityRepository {
  String? lastScope;
  bool dismissed = false;
  bool restored = false;
  bool allowRestore = true;
  String? restorationReason;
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
        if (scope == 'marketplace' && resolved)
          {'id':'hidden-listing-report','targetKind':'LISTING','reason':'FRAUD','reporterName':'Buyer','resolution':'HIDE',
            'target':{'body':'Hidden motor','author':{'name':'Seller'},'revision':4,
              'hiddenAt':restored?null:'2026-12-15T10:00:00Z','canRestore':allowRestore && !restored}},
        if (scope == 'community' && !resolved)
          {'id':'post-report','targetKind':'POST','reason':'SPAM','reporterName':'Reporter',
            'target':{'body':'Community post body','author':{'name':'Student'}}},
      ],
    };
  }
  @override
  Future<void> restoreReportedListing(String reportId,int revision,String reason) async {
    expect(reportId,'hidden-listing-report');
    expect(revision,4);
    restorationReason=reason;
    restored=true;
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
  testWidgets('owner can restore a hidden listing with a required reason and retain its report',(tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,900));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final repo=_Content();
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(
      child:AdminReportsCenter(contentRepository:repo,chatRepository:_Chat())))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marketplace reports (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resolved'));
    await tester.pumpAndSettle();
    expect(find.text('Not public'),findsOneWidget);
    await tester.tap(find.text('Restore & publish'));
    await tester.pumpAndSettle();
    final confirm=find.descendant(of:find.byType(AlertDialog),matching:find.text('Restore & publish'));
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('Enter a reason'),findsOneWidget);
    expect(repo.restored,isFalse);
    await tester.enterText(find.byType(TextFormField),'  Report was mistaken  ');
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(repo.restorationReason,'Report was mistaken');
    expect(find.text('Currently public'),findsOneWidget);
    expect(find.text('Hidden motor'),findsOneWidget);
    expect(find.text('Restore & publish'),findsNothing);
  });

  testWidgets('restoration button is absent when the server denies restoration',(tester) async {
    final repo=_Content()..allowRestore=false;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(
      child:AdminReportsCenter(contentRepository:repo,chatRepository:_Chat())))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marketplace reports (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resolved'));
    await tester.pumpAndSettle();
    expect(find.text('Hidden motor'),findsOneWidget);
    expect(find.text('Restore & publish'),findsNothing);
  });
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
