import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/services/social_refresh.dart';

class _Session extends AuthSession {
  AuthUser? viewer=const AuthUser(id:'viewer',name:'Viewer',email:'viewer@example.com',role:'USER');
  @override
  AuthUser? get user=>viewer;
}

void main() {
  testWidgets('refresh coalesces push events, polls when visible and stops on account change or disposal',(tester) async {
    final session=_Session();
    final events=StreamController<Map<String,dynamic>>.broadcast();
    var calls=0;
    var visible=true;
    final live=SocialRefresh(session:session,events:events.stream,
      canRefresh:()=>visible,refresh:() async { calls++; });
    addTearDown(() async { live.dispose(); await events.close(); session.dispose(); });
    events.add({'type':'activity_changed'});
    events.add({'type':'activity_changed'});
    await tester.pump();
    await tester.pump(const Duration(milliseconds:400));
    expect(calls,1);
    visible=false;
    await tester.pump(const Duration(seconds:9));
    await tester.pump(const Duration(milliseconds:400));
    expect(calls,1);
    visible=true;
    await tester.pump(const Duration(seconds:8));
    await tester.pump(const Duration(milliseconds:400));
    expect(calls,2);
    session.viewer=null;
    events.add({'type':'activity_changed'});
    await tester.pump();
    await tester.pump(const Duration(milliseconds:400));
    expect(calls,2);
    live.dispose();
    await tester.pump(const Duration(seconds:16));
    expect(calls,2);
  });
}
