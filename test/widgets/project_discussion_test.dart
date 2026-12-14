import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/project_discussion.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';

class _DiscussionRepo extends HardwareProjectsRepository {
  String? parent;
  String? body;
  bool sent = false;
  @override
  Future<Map<String,dynamic>> comments(String id, {int page = 1, String? parentId}) async {
    final root = {'id':'root','body':'Original question','parentId':null,'replyCount':sent ? 1 : 0,
      'author':{'id':'a','name':'Student'}};
    return {'items': parentId == null ? [root] : [
      if (sent) {'id':'reply','body':body,'parentId':'root','replyCount':0,'author':{'id':'b','name':'Engineer'}}
    ],'hasMore':false};
  }
  @override
  Future<void> comment(String id, String value, {String? parentId}) async {
    parent = parentId; body = value; sent = true;
  }
}
void main() {
  testWidgets('a reply is sent with its parent ID and displayed inside the thread', (tester) async {
    final repo = _DiscussionRepo();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: ProjectDiscussion(repository:repo,projectId:'project')))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    expect(find.text('Replying to Student'), findsOneWidget);
    final send = find.byWidgetPredicate((widget) =>
      widget is IconButton && widget.tooltip == 'Send comment');
    expect(send, findsOneWidget);
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    await tester.enterText(find.byType(TextField),'Design answer');
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    await tester.ensureVisible(send);
    await tester.pumpAndSettle();
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(repo.sent, isTrue);
    expect(repo.body, 'Design answer');
    expect(repo.parent,'root');
    expect(find.text('Design answer'), findsOneWidget);
    expect(find.text('Hide replies (1)'), findsOneWidget);
    await tester.tap(find.text('Hide replies (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Design answer'), findsNothing);
  });
}
