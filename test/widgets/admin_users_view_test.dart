import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/admin_users_view.dart';

void main() {
  final users = <AdminUser>[
    {'name':'Alice','username':'engineer.1','email':'a@example.com','role':'USER','status':'ACTIVE','emailVerifiedAt':'2026-12-01','createdAt':'2026-12-01'},
    {'name':'Bob','username':'builder','email':'b@example.com','role':'ADMIN','status':'SUSPENDED','emailVerifiedAt':null,'createdAt':'2026-12-02'},
    {'name':'Owner','role':'OWNER','status':'ACTIVE','createdAt':'2026-11-01'},
  ];
  test('filters user names, username, email, role and verification', () {
    expect(filterAdminUsers(users,search:'@ENGINEER.1').single['name'],'Alice');
    expect(filterAdminUsers(users,search:'b@example.com').single['name'],'Bob');
    expect(filterAdminUsers(users,role:'ADMIN',status:'SUSPENDED').single['name'],'Bob');
    expect(filterAdminUsers(users,verification:'Verified').single['name'],'Alice');
    expect(filterAdminUsers(users,verification:'Unverified').single['name'],'Bob');
    expect(filterAdminUsers(users,sort:'Oldest first').first['name'],'Owner');
    expect(filterAdminUsers(users,sort:'Name A–Z').first['name'],'Alice');
  });
  testWidgets('protected accounts expose details but not destructive actions', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440,900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller=TextEditingController();
    addTearDown(controller.dispose);
    final owner=users.last;
    final actions=<String>[];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(
      child:AdminUsersView(users:[owner],rows:[owner],total:1,page:0,
        searchController:controller,role:'All roles',status:'All statuses',
        verification:'All verification statuses',sort:'Newest first',
        onSearch:(_){},onRole:(_){},onStatus:(_){},onVerification:(_){},onSort:(_){},
        onPage:(_){},canChangeRole:(_)=>false,canChangeStatus:(_)=>false,
        onAction:(_,action)=>actions.add(action),onReset:(){}),
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open account details'));
    expect(actions,['details']);
    actions.clear();
    await tester.tap(find.byTooltip('Account actions'));
    await tester.pumpAndSettle();
    expect(find.text('View account details'),findsOneWidget);
    expect(find.text('Delete account'),findsNothing);
    expect(find.text('Suspend'),findsNothing);
    expect(find.text('Make administrator'),findsNothing);
    await tester.tap(find.text('View account details'));
    await tester.pumpAndSettle();
    expect(actions,['details']);
    expect(tester.takeException(),isNull);
  });

  testWidgets('account detail tabs show only relevant records and load once', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280,800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var loads=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()=>showDialog<void>(context:context,builder:(_)=>AdminUserDetailsDialog(
        user:users.first,canChangeRole:false,canChangeStatus:false,actionName:(value)=>'$value',
        load:() async {
          loads++;
          return {
            '_count':{'listings':0,'hardwareProjects':1,'purchases':0,'sales':0,'communityPosts':0},
            'membershipCount':0,'hardwareProjects':[{'title':'Example engineering project','status':'APPROVED','createdAt':'2026-12-01'}],
            'listings':[],'memberProjects':[],'purchases':[],'sales':[],'activity':[],
          };
        },
      )),child:const Text('Open dialog'),
    )))));
    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();
    expect(find.text('Account information'),findsOneWidget);
    expect(find.text('Example engineering project'),findsNothing);
    await tester.tap(find.widgetWithText(Tab,'Projects'));
    await tester.pumpAndSettle();
    expect(find.text('Example engineering project'),findsOneWidget);
    expect(find.text('Account information'),findsNothing);
    await tester.tap(find.widgetWithText(Tab,'Orders'));
    await tester.pumpAndSettle();
    expect(find.text('Purchases'),findsOneWidget);
    expect(find.text('Sales'),findsOneWidget);
    expect(find.text('Example engineering project'),findsNothing);
    expect(loads,1);
    expect(tester.takeException(),isNull);
  });

}
