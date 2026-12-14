import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/messaging.dart';
import 'package:engibridge/services/messaging_repository.dart';
import 'package:engibridge/screens/community_screen.dart';

class _ShareRepo extends MessagingRepository {
  final searches=<String>[];
  final sends=<String,List<String>>{};
  int inboxCalls=0;
  bool failBob=true;
  final alice=const ChatParticipant(id:'alice',name:'Alice',username:'alice');
  final bob=const ChatParticipant(id:'bob',name:'Bob',username:'bob');
  @override
  Future<ChatPage<ChatConversation>> inbox({int limit=30,String? before}) async {
    inboxCalls++;
    return const ChatPage(items:[],hasMore:false);
  }
  @override
  Future<List<ChatParticipant>> searchRecipients(String query) async {
    searches.add(query);
    return [alice,bob];
  }
  @override
  Future<ChatConversation> open(String recipientId) async => ChatConversation(id:recipientId,
    participantOne:const ChatParticipant(id:'viewer',name:'Viewer'),
    participantTwo:recipientId=='alice'?alice:bob,createdAt:DateTime(2026),updatedAt:DateTime(2026));
  @override
  Future<ChatMessage> sendText(String id,{required String clientMessageId,required String body}) async {
    sends.putIfAbsent(id,()=>[]).add(clientMessageId);
    if(id=='bob'&&failBob){failBob=false;throw StateError('temporary failure');}
    return ChatMessage(id:'message-$id',conversationId:id,senderId:'viewer',clientMessageId:clientMessageId,
      type:ChatMessageType.text,body:body,createdAt:DateTime(2026));
  }
}

void main(){
  testWidgets('sharing searches automatically and retries only failed recipients with stable keys',(tester) async {
    await tester.binding.setSurfaceSize(const Size(1200,900));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final repo=_ShareRepo();
    bool? sent;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(context)=>TextButton(
      onPressed:()async{sent=await showDialog<bool>(context:context,builder:(_)=>CommunitySendPostDialog(
        postId:'00000000-0000-0000-0000-000000000001',repository:repo));},child:const Text('Open share'))))));
    await tester.tap(find.text('Open share'));
    await tester.pumpAndSettle();
    expect(repo.inboxCalls,1);
    await tester.enterText(find.byType(TextField),'m');
    await tester.pump(const Duration(milliseconds:350));
    await tester.pumpAndSettle();
    expect(repo.searches,['m']);
    await tester.tap(find.text('Alice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bob'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send (2)'));
    await tester.pumpAndSettle();
    expect(repo.sends['alice']!.length,1);
    expect(repo.sends['bob']!.length,1);
    expect(find.text('Sent: 1'),findsOneWidget);
    await tester.tap(find.text('Send (1)'));
    await tester.pumpAndSettle();
    expect(sent,true);
    expect(repo.sends['alice']!.length,1);
    expect(repo.sends['bob']!.length,2);
    expect(repo.sends['bob']!.toSet().length,1);
    expect(repo.sends['alice']!.single,isNot(repo.sends['bob']!.first));
    expect(tester.takeException(),isNull);
  });
}
