import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/screens/project_team_dialog.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';

class _TeamRepository extends HardwareProjectsRepository {
  String? invitedEmail, invitedUser;
  bool accepted = false;
  @override
  Future<List<Map<String, dynamic>>> team(String id) async => [
    if (invitedEmail != null || invitedUser != null) {'id': 'membership', 'status': 'PENDING', 'user': {'name': 'Student'}},
  ];
  @override
  Future<List<Map<String, dynamic>>> searchMembers(String query) async => [
    {'id': 'student-id', 'name': 'Student', 'username': 'student.one'},
  ];
  @override
  Future<void> inviteUser(String id, String userId) async { invitedUser = userId; }
  @override
  Future<void> inviteMember(String id, String email) async { invitedEmail = email; }
  @override
  Future<List<Map<String, dynamic>>> invitations() async => [
    {'id': 'membership', 'status': accepted ? 'ACCEPTED' : 'PENDING',
      'project': {'title': 'CNC', 'status': 'APPROVED', 'owner': {'name': 'Owner'}}},
  ];
  @override
  Future<void> respondInvitation(String id, bool accept) async { accepted = accept; }
}

void main() {
  test('individual and team project payloads stay backwards compatible', () {
    final json = <String, dynamic>{'id': 'project', 'title': 'CNC', 'type': 'PERSONAL',
      'category': {'id': 1, 'name': 'Robotics'}, 'owner': {'id': 'owner', 'name': 'Owner'}};
    expect(HardwareProject.fromJson(json).members, isEmpty);
    final shared = HardwareProject.fromJson({...json, 'canManage': false, 'members': [
      {'user': {'id': 'student', 'name': 'Student'}},
      {'user': {'id': 'owner', 'name': 'Owner'}},
    ]});
    expect(shared.members.single.name, 'Student');
    expect(shared.canManage, isFalse);
  });

  testWidgets('owner sends an invitation without automatically adding an author', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _TeamRepository();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () => showProjectTeamDialog(context, repo, 'project'), child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Individual project'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'student@example.com');
    await tester.tap(find.text('Send invitation'));
    await tester.pumpAndSettle();
    expect(repo.invitedEmail, 'student@example.com');
    expect(find.text('Invitation pending'), findsOneWidget);
    expect(find.text('Team project'), findsOneWidget);
  });

  testWidgets('username search selects an account and invites its immutable ID', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _TeamRepository();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () => showProjectTeamDialog(context, repo, 'project'), child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '@student');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('@student.one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send invitation'));
    await tester.pumpAndSettle();
    expect(repo.invitedUser, 'student-id');
    expect(repo.invitedEmail, isNull);
    expect(find.text('Invitation pending'), findsOneWidget);
  });

  testWidgets('recipient accepts an invitation and can see their membership', (tester) async {
    final repo = _TeamRepository();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () => showProjectInvitationsDialog(context, repo), child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(repo.accepted, isTrue);
    expect(find.text('Accepted · Published'), findsOneWidget);
    expect(find.text('Leave team'), findsOneWidget);
  });
}
