import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/project_like_control.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';

class _Repo extends HardwareProjectsRepository {
  bool liked = false;
  bool failNext = false;
  final pages = <int>[];
  @override
  Future<Map<String,dynamic>> likeState(String id) async => {'liked': liked, 'count': liked ? 2 : 1};
  @override
  Future<Map<String,dynamic>> setLiked(String id, bool value) async {
    if (failNext) { failNext = false; throw StateError('failed'); }
    liked = value;
    return likeState(id);
  }
  @override
  Future<Map<String,dynamic>> likes(String id, {int page = 1}) async {
    pages.add(page);
    return {'items': [{'id': 'member$page', 'name': 'Liker $page', 'username': 'liker$page'}], 'hasMore': page == 1};
  }
}

void main() {
  testWidgets('project like toggles independently and shows the returned count', (tester) async {
    final repo = _Repo();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ProjectLikeControl(repository: repo, projectId: 'p'))));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byTooltip('Like project'));
    await tester.pumpAndSettle();
    expect(repo.liked, isTrue);
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byTooltip('Unlike project'));
    await tester.pumpAndSettle();
    expect(repo.liked, isFalse);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('failed toggle reloads authoritative state', (tester) async {
    final repo = _Repo()..failNext = true;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ProjectLikeControl(repository: repo, projectId: 'p'))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Like project'));
    await tester.pumpAndSettle();
    expect(repo.liked, isFalse);
    expect(find.byTooltip('Like project'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('count opens paginated liker list and selects a profile', (tester) async {
    final repo = _Repo();
    String? opened;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ProjectLikeControl(repository: repo, projectId: 'p', onOpenProfile: (id) => opened = id))));
    await tester.pumpAndSettle();
    expect(repo.pages, isEmpty);
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.text('Liker 1'), findsOneWidget);
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(repo.pages, [1,2]);
    expect(find.text('Liker 2'), findsOneWidget);
    await tester.tap(find.text('Liker 2'));
    await tester.pumpAndSettle();
    expect(opened, 'member2');
  });
}
