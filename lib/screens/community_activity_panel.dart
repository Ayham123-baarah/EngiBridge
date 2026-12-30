import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';
import '../models/messaging.dart';
import '../design_system/widgets/profile_identity_header.dart';
import 'community_screen.dart';
import 'public_profile_screen.dart';
import 'messaging_activity_screen.dart';

class CommunityActivityTile extends StatelessWidget {
  const CommunityActivityTile({super.key, required this.item, this.onReturned, this.onOpen});
  final Map<String,dynamic> item;
  final VoidCallback? onReturned;
  final Future<void> Function(Map<String,dynamic>)? onOpen;

  String _text(BuildContext context,String en,String ar) => context.isArabic ? ar : en;

  String _summary(BuildContext context) {
    if (item['kind'] == 'REACTION') {
      return _text(context,'Liked your post','أعجب بمنشورك');
    }
    return switch(item['kind']) {
      'TEAM_INVITATION' => _text(context,'You have a new project invitation','لديك دعوة مشروع جديدة'),
      'NEW_MESSAGE' => _text(context,'You have a new message','لديك رسالة جديدة'),
      'PROJECT_LIKE' => _text(context,'Liked your project','أعجب بمشروعك'),
      'PROJECT_COMMENT' => _text(context,'Commented on your project','علّق على مشروعك'),
      'PROJECT_REPLY' => _text(context,'Replied to your project comment','ردّ على تعليقك في المشروع'),
      'PROJECT_COMMENT_LIKE' || 'COMMENT_LIKE' => _text(context,'Liked your comment','أعجب بتعليقك'),
      'TEAM_ACCEPTED' => _text(context,'Accepted your project invitation','قبل دعوتك للمشروع'),
      'TEAM_DECLINED' => _text(context,'Declined your project invitation','رفض دعوتك للمشروع'),
      'TEAM_REMOVED' => _text(context,'Removed you from the project team','أزالك من فريق المشروع'),
      'TEAM_LEFT' => _text(context,'Left your project team','غادر فريق مشروعك'),
      'PROJECT_APPROVED' => _text(context,'Your project was approved','تم قبول مشروعك'),
      'PROJECT_REJECTED' => _text(context,'Your project was rejected','تم رفض مشروعك'),
      'PROJECT_HIDDEN' => _text(context,'Your project was unpublished','تم إلغاء نشر مشروعك'),
      'PROJECT_RESTORED' => _text(context,'Your project was restored','تمت استعادة مشروعك'),
      'LISTING_ORDER_CREATED' => _text(context,'Sent you a purchase request','أرسل إليك طلب شراء'),
      'LISTING_ORDER_ACCEPTED' => _text(context,'Accepted your order','قبل طلبك'),
      'LISTING_ORDER_REJECTED' => _text(context,'Rejected your order','رفض طلبك'),
      'LISTING_ORDER_CANCELLED' => _text(context,'Cancelled the order','ألغى الطلب'),
      'LISTING_ORDER_COMPLETED' => _text(context,'Confirmed receipt of the order','أكد استلام الطلب'),
      'LISTING_APPROVED' => _text(context,'Your listing was approved','تم قبول إعلانك'),
      'LISTING_REJECTED' => _text(context,'Your listing was rejected','تم رفض إعلانك'),
      'REPORT_ACTIONED' => _text(context,'Action was taken on your report','تم اتخاذ إجراء بشأن بلاغك'),
      'REPORT_DISMISSED' => _text(context,'Your report was dismissed','تم رفض بلاغك'),
      'CHAT_REPORT_RESOLVED' => _text(context,'Your chat report was reviewed','تمت مراجعة بلاغ المحادثة'),
      'CONTENT_HIDDEN' => _text(context,'Your content was hidden after review','تم إخفاء محتواك بعد المراجعة'),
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
    final rawAuthor = item['author'];
    final author = rawAuthor is Map ? ChatParticipant.fromJson(Map<String,dynamic>.from(rawAuthor)) : null;
    final date = DateTime.tryParse(item['createdAt'] as String? ?? '')?.toLocal();
    final unread = item['unread'] == true;
    final hasTarget = onOpen != null
      ? item['projectId'] is String || item['listingId'] is String ||
        item['orderId'] is String || item['postId'] is String ||
        item['conversationId'] is String || (item['kind'] == 'FOLLOW' && author != null)
      : item['postId'] is String || author != null;
    final actionable = hasTarget || (unread && onOpen != null);
    final icon = switch(item['kind']) {
      'REACTION' || 'PROJECT_LIKE' || 'PROJECT_COMMENT_LIKE' || 'COMMENT_LIKE' => Icons.favorite,
      'TEAM_INVITATION' => Icons.group_add_outlined, 'NEW_MESSAGE' => Icons.chat_bubble_outline,
      'PROJECT_COMMENT' => Icons.chat_bubble_outline, 'PROJECT_REPLY' => Icons.reply,
      'TEAM_ACCEPTED' || 'TEAM_DECLINED' || 'TEAM_REMOVED' || 'TEAM_LEFT' => Icons.group_outlined,
      'LISTING_ORDER_CREATED' || 'LISTING_ORDER_ACCEPTED' || 'LISTING_ORDER_REJECTED' ||
      'LISTING_ORDER_CANCELLED' || 'LISTING_ORDER_COMPLETED' => Icons.shopping_bag_outlined,
      'PROJECT_APPROVED' || 'PROJECT_RESTORED' || 'LISTING_APPROVED' => Icons.check_circle_outline,
      'PROJECT_REJECTED' || 'PROJECT_HIDDEN' || 'LISTING_REJECTED' || 'CONTENT_HIDDEN' => Icons.info_outline,
      'REPORT_ACTIONED' || 'REPORT_DISMISSED' || 'CHAT_REPORT_RESOLVED' => Icons.flag_outlined, 'COMMENT' => Icons.chat_bubble_outline,
      'REPLY' => Icons.reply, 'FOLLOW' => Icons.person_add_alt_1_outlined,
      'MENTION' => Icons.alternate_email, _ => Icons.forum_outlined,
    };
    return Material(color: unread ? theme.colorScheme.secondary.withValues(alpha:.09) : theme.colorScheme.surface,
      borderRadius:BorderRadius.circular(12),child:ListTile(
        dense:true,contentPadding:const EdgeInsets.symmetric(horizontal:10,vertical:2),
        leading:SizedBox(width:46,height:46,child:Stack(clipBehavior:Clip.none,children:[
          if (author != null) ProfileAvatar(name:author.name,url:author.avatarUrl,radius:21)
          else CircleAvatar(radius:21,backgroundColor:theme.colorScheme.secondaryContainer,
            foregroundColor:theme.colorScheme.onSecondaryContainer,child:const Icon(Icons.notifications_outlined)),
          PositionedDirectional(end:0,bottom:0,child:CircleAvatar(radius:10,backgroundColor:theme.colorScheme.secondary,
            foregroundColor:theme.colorScheme.onSecondary,child:Icon(icon,size:12))),
        ])),
        title:Text.rich(TextSpan(children:[if (author != null) TextSpan(text:author.name,style:const TextStyle(fontWeight:FontWeight.w700)),TextSpan(text:author == null ? _summary(context) : ' · ${_summary(context)}')]),maxLines:2,overflow:TextOverflow.ellipsis),
        subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          if ((item['preview'] as String? ?? '').isNotEmpty) Text(item['preview'] as String,maxLines:1,overflow:TextOverflow.ellipsis,style:theme.textTheme.bodySmall?.copyWith(color:theme.colorScheme.onSurfaceVariant)),
          if (date != null) Text(notificationAge(date,DateTime.now(),arabic:context.isArabic),style:theme.textTheme.bodySmall?.copyWith(color:theme.colorScheme.secondary)),
        ]),
        trailing:unread ? Icon(Icons.circle,size:9,color:theme.colorScheme.secondary) : hasTarget ? const Icon(Icons.chevron_right) : null,
        onTap:actionable ? () async {
          if (onOpen != null) {
            await onOpen!(item);
            return;
          }
          final postId = item['postId'] as String?;
          if (postId != null) {
            await openCommunityView(context,postId:postId,focusCommentId:item['commentId'] as String?);
          } else if (author != null) {
            await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => PublicProfileScreen(userId:author.id)));
          }
          if (context.mounted) onReturned?.call();
        } : null));
  }
}
