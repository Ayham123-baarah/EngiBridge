import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';
import '../models/messaging.dart';
import '../design_system/widgets/profile_identity_header.dart';
import 'community_screen.dart';
import 'public_profile_screen.dart';
import 'messaging_activity_screen.dart';

class CommunityActivityTile extends StatelessWidget {
  const CommunityActivityTile({super.key, required this.item, this.onReturned});
  final Map<String,dynamic> item;
  final VoidCallback? onReturned;

  String _text(BuildContext context,String en,String ar) => context.isArabic ? ar : en;

  String _summary(BuildContext context,List<String> types) {
    if (item['kind'] == 'REACTION') {
      final labels = [
        for (final type in types) switch(type) {
          'LIKE' => _text(context,'Like','إعجاب'),
          'HELPFUL' => _text(context,'Helpful','مفيد'),
          'INSPIRING' => _text(context,'Inspiring','ملهم'),
          _ => type,
        },
      ];
      return labels.isEmpty ? _text(context,'Reacted to your post','تفاعل مع منشورك') :
        '${_text(context,'Reacted to your post','تفاعل مع منشورك')} · ${labels.join(context.isArabic ? '، ' : ', ')}';
    }
    return switch(item['kind']) {
      'COMMENT' => _text(context,'Commented on your post','علّق على منشورك'),
      'REPLY' => _text(context,'Replied to your comment','ردّ على تعليقك'),
      'FOLLOW' => _text(context,'Started following you','بدأ بمتابعتك'),
      'MENTION' => _text(context,'Mentioned you','أشار إليك'),
      _ => _text(context,'Community activity','نشاط المجتمع'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final author = ChatParticipant.fromJson(Map<String,dynamic>.from(item['author'] as Map));
    final date = DateTime.tryParse(item['createdAt'] as String? ?? '')?.toLocal();
    final unread = item['unread'] == true;
    final types = List<String>.from(item['reactionTypes'] as List? ?? []);
    final icons = item['kind'] == 'REACTION' ? [
      for (final type in types) switch(type) {
        'LIKE' => Icons.favorite, 'HELPFUL' => Icons.thumb_up_outlined,
        'INSPIRING' => Icons.lightbulb_outline, _ => Icons.favorite_border,
      },
      if (types.isEmpty) Icons.favorite_border,
    ] : <IconData>[switch(item['kind']) {
      'COMMENT' => Icons.chat_bubble_outline, 'REPLY' => Icons.reply,
      'FOLLOW' => Icons.person_add_alt_1_outlined, 'MENTION' => Icons.alternate_email,
      _ => Icons.forum_outlined,
    }];
    return Material(color: unread ? theme.colorScheme.secondary.withValues(alpha:.09) : theme.colorScheme.surface,
      borderRadius:BorderRadius.circular(12),child:ListTile(
        contentPadding:const EdgeInsets.symmetric(horizontal:12,vertical:4),
        leading:ProfileAvatar(name:author.name,url:author.avatarUrl,radius:22),
        title:Text(author.name,style:TextStyle(fontWeight:unread ? FontWeight.w700 : FontWeight.w500)),
        subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(_summary(context,types)),
          if (date != null) Text(notificationAge(date,DateTime.now(),arabic:context.isArabic),style:theme.textTheme.bodySmall),
          const SizedBox(height:4),
          Wrap(spacing:6,children:[for(final icon in icons) Icon(icon,size:15,color:theme.colorScheme.secondary)]),
        ]),
        trailing:unread ? Icon(Icons.circle,size:9,color:theme.colorScheme.secondary) : const Icon(Icons.chevron_right),
        onTap:() async {
          final postId = item['postId'] as String?;
          if (postId != null) {
            await openCommunityView(context,postId:postId);
          } else {
            await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => PublicProfileScreen(userId:author.id)));
          }
          if (context.mounted) onReturned?.call();
        }));
  }
}
