import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/community_screen.dart';
import 'package:engibridge/services/community_repository.dart';

class _Feed extends CommunityRepository {
  int commentRequests = 0;
  String? lastScope;
  int likesRequests=0;
  @override
  Future<Map<String,dynamic>> likes(String id,{int page=1}) async {
    likesRequests++;
    return {'items':[{'id':'member','name':'Test Liker','username':'test_liker'}],'hasMore':false};
  }
  bool liked=false, saved=false, emptyFollowing=false;
  Completer<void>? pendingReaction;
  @override
  Future<void> react(String id,String type,bool active) async {
    if(pendingReaction!=null) { await pendingReaction!.future; }
    if(type=='LIKE') { liked=active; }
    if(type=='SAVE') { saved=active; }
  }
  @override
  Future<Map<String,dynamic>> feed({String scope='all',String? type,String query='',int page=1,String? authorId,String? postId}) async {
    lastScope=scope;
    if(scope=='liked' && !liked) { return {'items':[],'hasMore':false}; }
    if(scope=='following' && emptyFollowing) { return {'items':[],'hasMore':false}; }
    return {'items':[
      {'id':'post-1','author':{'id':'author-1','name':'Test Author','username':'test_author'},
        'createdAt':'2026-12-14T12:00:00Z','type':'GENERAL','body':'Engineering test post',
        'myReactions':<String>[if(liked)'LIKE',if(saved)'SAVE'], 'reactionCount':liked?1:0,'commentCount':1,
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
Widget _screen(_Feed repository,{bool saved=false,bool liked=false,VoidCallback? onFindPeople}) => MaterialApp(home:Scaffold(body:CommunityScreen(
  repository:repository,onFindPeople:onFindPeople,onProjects:null,savedOnly:saved,likedOnly:liked)));

void main() {
  testWidgets('opening a comment notification expands the post discussion',(tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,1000));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final repo=_Feed();
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:CommunityScreen(
      repository:repo,onFindPeople:null,onProjects:null,postId:'post-1',focusCommentId:'comment-1'))));
    await tester.pumpAndSettle();
    expect(find.text('Thread test comment'),findsOneWidget);
    expect(repo.commentRequests,1);
    expect(tester.takeException(),isNull);
  });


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
  testWidgets('a pending like cannot race a tab switch and persists across feeds',(tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,1000));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final repo=_Feed()..pendingReaction=Completer<void>();
    await tester.pumpWidget(_screen(repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Like'));
    await tester.pumpAndSettle();
    expect(find.text('1 like'),findsOneWidget);
    await tester.tap(find.text('For you'));
    await tester.pumpAndSettle();
    expect(repo.lastScope,'all');
    repo.pendingReaction!.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.text('For you'));
    await tester.pumpAndSettle();
    expect(repo.lastScope,'forYou');
    expect(find.text('1 like'),findsOneWidget);
    expect(find.byIcon(Icons.favorite),findsNWidgets(2));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();
    expect(find.text('1 like'),findsOneWidget);
    expect(find.byIcon(Icons.bookmark),findsOneWidget);
  });

  testWidgets('empty following offers member discovery instead of creating posts',(tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,1000));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final repo=_Feed()..emptyFollowing=true;
    var discoveries=0;
    await tester.pumpWidget(_screen(repo,onFindPeople:()=>discoveries++));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Following'));
    await tester.pumpAndSettle();
    expect(find.text('No posts from people you follow yet'),findsOneWidget);
    expect(find.text('Create post'),findsNothing);
    await tester.tap(find.text('Find members'));
    expect(discoveries,1);
    await tester.tap(find.text('Explore latest posts'));
    await tester.pumpAndSettle();
    expect(repo.lastScope,'all');
    expect(find.text('Engineering test post'),findsOneWidget);
  });

  testWidgets('liked collection lists own likes and removes an unliked post',(tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,1000));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final repo=_Feed()..liked=true;
    await tester.pumpWidget(_screen(repo,liked:true));
    await tester.pumpAndSettle();
    expect(repo.lastScope,'liked');
    expect(find.text('Engineering test post'),findsOneWidget);
    expect(find.text('Latest'),findsNothing);
    await tester.tap(find.text('Like'));
    await tester.pumpAndSettle();
    expect(find.text('Engineering test post'),findsNothing);
    expect(find.text('No liked posts yet'),findsOneWidget);
  });

  testWidgets('tapping like count lists the members who liked a post',(tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,1000));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final repo=_Feed()..liked=true;
    await tester.pumpWidget(_screen(repo));
    await tester.pumpAndSettle();
    expect(repo.likesRequests,0);
    await tester.tap(find.text('1 like'));
    await tester.pumpAndSettle();
    expect(repo.likesRequests,1);
    expect(find.text('Test Liker'),findsOneWidget);
    expect(find.text('@test_liker'),findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Test Liker'),findsNothing);
  });

}
