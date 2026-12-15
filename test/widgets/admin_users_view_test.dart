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
}
