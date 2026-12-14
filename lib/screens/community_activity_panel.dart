import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';
import '../services/community_repository.dart';
import '../services/auth_session.dart';
import '../models/messaging.dart';
import '../design_system/widgets/profile_identity_header.dart';
import 'community_screen.dart';
import 'public_profile_screen.dart';
import 'messaging_activity_screen.dart';

class CommunityActivityPanel extends StatefulWidget {
  const CommunityActivityPanel({super.key,required this.onBack,this.onClose,this.onReadChanged});
  final VoidCallback onBack;
  final VoidCallback? onClose,onReadChanged;
  @override
  State<CommunityActivityPanel> createState() => _CommunityActivityPanelState();
}
class _CommunityActivityPanelState extends State<CommunityActivityPanel> {
  final _repo = CommunityRepository();
  final _owner = authSession.user;
  List<Map<String,dynamic>> _items = [];
  String? _snapshot;
  bool _loading = false,_failed = false,_marking = false,_unreadOnly = false;
  bool get _current => mounted && identical(authSession.user,_owner);
  @override
  void initState() { super.initState(); _load(); }
  String _text(String en,String ar) => context.isArabic ? ar : en;
  Future<void> _load() async {
    if (!_current || _loading) return;
    setState(() { _loading = true; _failed = false; });
    try {
      final result = await _repo.activity();
      if (_current) setState(() { _items = communityItems(result); _snapshot = result['snapshot'] as String?; });
    } catch (_) { if (_current) setState(() => _failed = true); }
    finally { if (_current) setState(() => _loading = false); }
  }
  Future<void> _mark() async {
    final snapshot = _snapshot;
    if (_marking || snapshot == null || !_current) return;
    setState(() => _marking = true);
    try {
      await _repo.markActivityRead(snapshot);
      if (!_current) return;
      widget.onReadChanged?.call();
      await _load();
    } catch (_) { if (_current) setState(() => _failed = true); }
    finally { if (_current) setState(() => _marking = false); }
  }
  Future<void> _open(Map<String,dynamic> item,ChatParticipant author) async {
    final postId = item['postId'] as String?;
    if (postId != null) {
      await openCommunityView(context,postId:postId);
    } else {
      await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => PublicProfileScreen(userId:author.id)));
    }
    if (_current) await _load();
  }
  String _summary(String kind) => switch (kind) {
    'REACTION' => _text('Reacted to your post','تفاعل مع منشورك'),
    'COMMENT' => _text('Commented or replied','علّق أو ردّ عليك'),
    'FOLLOW' => _text('Started following you','بدأ بمتابعتك'),
    'MENTION' => _text('Mentioned you','أشار إليك'),
    _ => _text('Community activity','نشاط المجتمع'),
  };
  @override
  Widget build(BuildContext context) {
    if (!_current) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final rows = _items.where((r) => !_unreadOnly || r['unread'] == true).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch,children: [
      Padding(padding: const EdgeInsets.all(10),child: Row(children: [
        IconButton(onPressed:widget.onBack,tooltip:_text('Back','رجوع'),icon:const Icon(Icons.arrow_back)),
        Expanded(child:Text(_text('Community activity','نشاط المجتمع'),style:theme.textTheme.titleLarge)),
        IconButton(onPressed:_loading ? null : _load,tooltip:_text('Refresh','تحديث'),icon:const Icon(Icons.refresh)),
        if (widget.onClose != null) IconButton(onPressed:widget.onClose,icon:const Icon(Icons.close)),
      ])),
      Padding(padding: const EdgeInsets.symmetric(horizontal:12),child: Wrap(spacing:8,runSpacing:4,children: [
        ChoiceChip(label:Text(_text('All','الكل')),selected:!_unreadOnly,onSelected:(_) => setState(() => _unreadOnly = false)),
        ChoiceChip(label:Text(_text('Unread','غير مقروءة')),selected:_unreadOnly,onSelected:(_) => setState(() => _unreadOnly = true)),
        TextButton.icon(onPressed:_marking || _loading || !_items.any((r) => r['unread']==true) ? null : _mark,
          icon:const Icon(Icons.done_all),label:Text(_text('Mark all as read','تحديد الكل كمقروء'))),
      ])),
      const Divider(height:1),
      if (_loading) const LinearProgressIndicator(minHeight:2),
      if (_failed) TextButton(onPressed:_load,child:Text(_text('Unable to load or update. Retry','تعذر التحميل أو التحديث. حاول مجدداً'))),
      Expanded(child: rows.isEmpty ? Center(child: Text(_text('No community activity','لا يوجد نشاط للمجتمع'))) :
        ListView.builder(padding:const EdgeInsets.all(10),itemCount:rows.length,itemBuilder:(context,index) {
          final row = rows[index];
          final author = ChatParticipant.fromJson(Map<String,dynamic>.from(row['author'] as Map));
          final created = DateTime.tryParse(row['createdAt'] as String? ?? '')?.toLocal();
          return ListTile(selected:row['unread']==true,selectedTileColor:theme.colorScheme.secondary.withValues(alpha:.10),
            shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),
            leading:ProfileAvatar(name:author.name,url:author.avatarUrl,radius:21),
            title:Text(author.name,style:const TextStyle(fontWeight:FontWeight.w600)),
            subtitle:Text('${_summary(row['kind'] as String)}${created == null ? '' : ' · ${notificationAge(created,DateTime.now(),arabic:context.isArabic)}'}'),
            trailing:row['unread']==true ? Icon(Icons.circle,size:9,color:theme.colorScheme.secondary) : const Icon(Icons.chevron_right),
            onTap:() => _open(row,author));
        })),
    ]);
  }
}
