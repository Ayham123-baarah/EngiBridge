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

  String _summary(BuildContext context) {
    if (item['kind'] == 'REACTION') {
      return _text(context,'Liked your post','أعجب بمنشورك');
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
    final icon = switch(item['kind']) {
      'REACTION' => Icons.favorite, 'COMMENT' => Icons.chat_bubble_outline,
      'REPLY' => Icons.reply, 'FOLLOW' => Icons.person_add_alt_1_outlined,
      'MENTION' => Icons.alternate_email, _ => Icons.forum_outlined,
    };
    return Material(color: unread ? theme.colorScheme.secondary.withValues(alpha:.09) : theme.colorScheme.surface,
      borderRadius:BorderRadius.circular(12),child:ListTile(
        dense:true,contentPadding:const EdgeInsets.symmetric(horizontal:10,vertical:2),
        leading:SizedBox(width:46,height:46,child:Stack(clipBehavior:Clip.none,children:[
          ProfileAvatar(name:author.name,url:author.avatarUrl,radius:21),
          PositionedDirectional(end:0,bottom:0,child:CircleAvatar(radius:10,backgroundColor:theme.colorScheme.secondary,
            foregroundColor:theme.colorScheme.onSecondary,child:Icon(icon,size:12))),
        ])),
        title:Text.rich(TextSpan(children:[TextSpan(text:author.name,style:const TextStyle(fontWeight:FontWeight.w700)),TextSpan(text:' · ${_summary(context)}')]),maxLines:2,overflow:TextOverflow.ellipsis),
        subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          if ((item['preview'] as String? ?? '').isNotEmpty) Text(item['preview'] as String,maxLines:1,overflow:TextOverflow.ellipsis,style:theme.textTheme.bodySmall?.copyWith(color:theme.colorScheme.onSurfaceVariant)),
          if (date != null) Text(notificationAge(date,DateTime.now(),arabic:context.isArabic),style:theme.textTheme.bodySmall?.copyWith(color:theme.colorScheme.secondary)),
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
