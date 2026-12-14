import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/community_screen.dart';
import 'package:engibridge/services/community_repository.dart';

class _Feed extends CommunityRepository {
  int commentRequests = 0;
  String? lastScope;
  @override
  Future<Map<String,dynamic>> feed({String scope='all',String? type,String query='',int page=1,String? authorId,String? postId}) async {
    lastScope=scope;
    return {'items':[
      {'id':'post-1','author':{'id':'author-1','name':'Test Author','username':'test_author'},
        'createdAt':'2026-12-14T12:00:00Z','type':'GENERAL','body':'Engineering test post',
        'myReactions':<String>[], 'reactionCount':0,'commentCount':1,
        'recentComments':[{'id':'comment-1','body':'Thread test comment','author':{'id':'author-2','name':'Test Reader'}}]},
    ],'hasMore':false};
  }
  @override
  Future<Map<String,dynamic>> comments(String id,{int page=1}) async {
    commentRequests++;
    return {'items':[{'id':'comment-1','body':'Thread test comment','author':{'id':'author-2','name':'Test Reader'},
      'createdAt':'2026-12-14T12:01:00Z'}],'hasMore':false};
  }
}
Widget _screen(_Feed repository,{bool saved=false}) => MaterialApp(home:Scaffold(body:CommunityScreen(
  repository:repository,onFindPeople:null,onProjects:null,savedOnly:saved)));

void main() {
  testWidgets('general feed hides ordinary tags and comments until expanded', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo=_Feed();
    await tester.pumpWidget(_screen(repo));
    await tester.pumpAndSettle();
    expect(find.text('Engineering test post'),findsOneWidget);
    expect(find.text('General post'),findsNothing);
    expect(find.text('Latest'),findsOneWidget);
    expect(find.text('For you'),findsOneWidget);
    expect(find.text('Following'),findsOneWidget);
    expect(find.text('My posts'),findsNothing);
    expect(find.text('Saved posts'),findsNothing);
    expect(find.text('Thread test comment'),findsNothing);
    expect(repo.commentRequests,0);
    await tester.ensureVisible(find.text('Comment'));
    await tester.tap(find.text('Comment'));
    await tester.pumpAndSettle();
    expect(repo.commentRequests,1);
    expect(find.text('Thread test comment'),findsOneWidget);
    expect(find.byType(TextField),findsOneWidget);
    await tester.tap(find.text('Comment'));
    await tester.pumpAndSettle();
    expect(find.text('Thread test comment'),findsNothing);
    expect(tester.takeException(),isNull);
  });

  testWidgets('saved collection uses saved scope and does not show the main feed composer', (tester) async {
    final repo=_Feed();
    await tester.pumpWidget(_screen(repo,saved:true));
    await tester.pumpAndSettle();
    expect(repo.lastScope,'saved');
    expect(find.text('Engineering test post'),findsOneWidget);
    expect(find.text('Latest'),findsNothing);
    expect(find.text('Share a question, idea or update…'),findsNothing);
    expect(tester.takeException(),isNull);
  });
}
