import '../services/sound_service.dart';
import '../utils/community_counts.dart';
import 'dart:async';
import '../services/social_refresh.dart';
import '../services/messaging_repository.dart';
import '../services/hardware_projects_repository.dart';
import 'hardware_projects_screen.dart';
import 'components_screen.dart';
import 'public_profile_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:file_selector/file_selector.dart';
import '../services/profile_identity_repository.dart';
import '../utils/community_download.dart';
import '../utils/community_attachment_name.dart';
import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_section_heading.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/community_repository.dart';
import '../l10n/engi_localization.dart';
import 'messaging_activity_screen.dart';

const _types = <String, String>{
  'GENERAL': 'General post', 'QUESTION': 'Question', 'DISCUSSION': 'Discussion',
  'PROJECT_UPDATE': 'Project update', 'EDUCATIONAL': 'Educational',
  'OPPORTUNITY': 'Opportunity', 'TEAMMATES': 'Looking for teammates',
};
const _arabic = <String, String>{
  'Photo': 'صورة', 'Ask a question': 'اطرح سؤالاً', 'File': 'ملف', 'Share project': 'شارك مشروعاً',
  'Start a conversation': 'ابدأ نقاشاً', 'No matching posts yet': 'لا توجد منشورات مطابقة بعد',
  'Share what you are building, learning or exploring.': 'شارك ما تبنيه أو تتعلمه أو تستكشفه.',
  'No posts from people you follow yet': 'لا توجد منشورات ممن تتابعهم بعد',
  'Find engineers to follow, or explore the latest posts.': 'ابحث عن مهندسين لمتابعتهم أو استكشف أحدث المنشورات.',
  'Explore latest posts': 'استكشف أحدث المنشورات', 'No saved posts yet': 'لا توجد منشورات محفوظة بعد',
  'Post type': 'نوع المنشور', 'Refresh feed': 'تحديث المنشورات', 'Community navigation': 'تنقل المجتمع',
  'People reacted': 'أشخاص تفاعلوا', 'Recent comments': 'أحدث التعليقات', 'View all comments': 'عرض كل التعليقات',
  'Reactions': 'تفاعلات', 'Shared project': 'مشروع مشارك', 'Shared component': 'قطعة مشاركة',
  'Shared listing': 'إعلان مشارك', 'View details': 'عرض التفاصيل', 'Photos': 'صور',
  'Previous image': 'الصورة السابقة', 'Next image': 'الصورة التالية',
  'Engineering document': 'مستند هندسي', 'PDF document': 'مستند PDF', 'Discussion thread': 'سلسلة النقاش',
  'Write your thoughts': 'شارك أفكارك', 'Discover': 'استكشف', 'My community': 'مجتمعي',
  'General post': 'منشور عام', 'Question': 'سؤال', 'Discussion': 'نقاش',
  'Project update': 'تحديث مشروع', 'Educational': 'محتوى تعليمي',
  'Opportunity': 'فرصة', 'Looking for teammates': 'البحث عن فريق',
  'Create post': 'إنشاء منشور', 'Edit post': 'تعديل المنشور', 'Delete post?': 'حذف المنشور؟',
  'Share a question, idea or update…': 'شارك سؤالاً أو فكرة أو تحديثاً…',
  'Search posts': 'البحث في المنشورات', 'Latest': 'الأحدث', 'My posts': 'منشوراتي',
  'Liked posts': 'المنشورات المعجب بها', 'No liked posts yet': 'لا توجد منشورات أعجبتك بعد',
  'Likes': 'الإعجابات', 'No likes yet': 'لا توجد إعجابات بعد',
  'Saved posts': 'المحفوظات', 'All types': 'جميع الأنواع', 'Post': 'نشر',
  'Comments': 'التعليقات', 'Write a comment…': 'اكتب تعليقاً…', 'Send': 'إرسال',
  'Like': 'إعجاب', 'Helpful': 'مفيد', 'Inspiring': 'ملهم', 'Save': 'حفظ',
  'Load more': 'عرض المزيد', 'No posts found': 'لا توجد منشورات',
  'Unable to load. Retry': 'تعذر التحميل. أعد المحاولة',
  'Unable to complete this action. Please retry.': 'تعذر تنفيذ العملية. أعد المحاولة.',
  'Explore the network': 'استكشف المجتمع', 'Find members': 'البحث عن الأعضاء',
  'Explore projects': 'استكشاف المشاريع', 'Topics': 'المواضيع',
  'Search with #Arduino or another hashtag.': 'ابحث باستخدام وسم مثل #Arduino.',
  'Add files': 'إرفاق ملفات', 'Share an engineering item': 'مشاركة عنصر هندسي',
  'Project': 'مشروع', 'Component': 'قطعة', 'Listing': 'إعلان بيع',
  'Search': 'بحث', 'Choose item': 'اختر عنصراً', 'Download': 'تنزيل',
  'Remove attachment?': 'إزالة المرفق؟', 'Open image': 'فتح الصورة',
  'Up to 4 files, 5 MiB each': 'حتى ٤ ملفات، ٥ ميبيبايت لكل ملف',
  'Member not found': 'لم يتم العثور على العضو', 'Remove shared item': 'إزالة العنصر المشارك',
  'Report post': 'الإبلاغ عن المنشور', 'Report comment': 'الإبلاغ عن التعليق',
  'Block member': 'حظر العضو', 'Blocked members': 'الأعضاء المحظورون',
  'Unblock': 'إلغاء الحظر', 'Block': 'حظر', 'Report': 'إبلاغ',
  'Report sent': 'تم إرسال البلاغ', 'Reason': 'السبب', 'Additional details': 'تفاصيل إضافية',
  'Spam': 'محتوى مزعج', 'Harassment': 'إساءة', 'Fraud': 'احتيال', 'Other': 'أخرى',
  'Block this member?': 'حظر هذا العضو؟', 'No blocked members': 'لا يوجد أعضاء محظورون',
  'For you': 'لك', 'Repost': 'إعادة نشر', 'Reposted': 'أعاد النشر',
  'Open original post': 'فتح المنشور الأصلي', 'Send post': 'إرسال المنشور',
  'Post sent': 'تم إرسال المنشور', 'Post reposted': 'تمت إعادة النشر',
  'Community post': 'منشور المجتمع', 'Member posts': 'منشورات العضو',
  'Search recipients': 'البحث عن المستلمين', 'Confirm send': 'تأكيد الإرسال',
  'Recent conversations': 'المحادثات الأخيرة', 'Search results': 'نتائج البحث', 'No matching members': 'لا يوجد أعضاء مطابقون',
  'No recent conversations. Search for a member.': 'لا توجد محادثات حديثة. ابحث عن عضو.', 'Enter a username after @': 'أدخل اسم المستخدم بعد @',
  'Discard changes?': 'تجاهل التغييرات؟', 'Your unsaved changes will be lost.': 'ستفقد تغييراتك غير المحفوظة.',
  'Keep editing': 'متابعة الكتابة', 'Discard': 'تجاهل', 'Selected': 'تم اختيار', 'Sent': 'تم الإرسال',
  'Some recipients could not receive the post. Retry to send only to the remaining recipients.': 'تعذر الإرسال لبعض المستلمين. أعد المحاولة للإرسال إلى المستلمين المتبقين فقط.',
  'Following': 'أتابعهم', 'Follow': 'متابعة', 'Unfollow': 'إلغاء المتابعة',
  'Trending topics': 'المواضيع الرائجة', 'Suggested people': 'أشخاص مقترحون',
  'No trending topics yet': 'لا توجد مواضيع رائجة بعد', 'No suggestions yet': 'لا توجد اقتراحات بعد',
  'Comment': 'تعليق', 'Replies': 'ردود', 'View replies': 'عرض الردود', 'Hide replies': 'إخفاء الردود', 'Original comment unavailable': 'التعليق الأصلي غير متاح',
  'Reply': 'رد', 'Replying to': 'رد على', 'Best answer': 'أفضل إجابة',
  'Mark best answer': 'اختيار أفضل إجابة', 'Remove best answer': 'إلغاء أفضل إجابة',
  'Solved': 'تم الحل', 'Close': 'إغلاق',
  'Delete': 'حذف', 'Edit': 'تعديل', 'Cancel': 'إلغاء', 'No comments yet': 'لا توجد تعليقات بعد',
};
String _tr(BuildContext context, String text) => context.isArabic ? (_arabic[text] ?? context.tr(text)) : text;

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, required this.onFindPeople, required this.onProjects,
    this.onOpenProfile, this.repository, this.avatarUrl, this.onOpenReference, this.authorId, this.postId, this.focusCommentId, this.initialQuery = '', this.savedOnly = false, this.likedOnly = false});
  final VoidCallback? onFindPeople, onProjects;
  final ValueChanged<String>? onOpenProfile;
  final CommunityRepository? repository;
  final String? avatarUrl;
  final Future<void> Function(String kind, String id)? onOpenReference;
  final String? authorId, postId, focusCommentId;
  final String initialQuery;
  final bool savedOnly, likedOnly;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late final _repo = widget.repository ?? CommunityRepository();
  late final _query = TextEditingController(text: widget.initialQuery);
  final _scrollController = ScrollController();
  final _owner = authSession.user;
  final _posts = <Map<String, dynamic>>[];
  final _expandedComments = <String>{};
  late String _scope = widget.savedOnly ? 'saved' : widget.likedOnly ? 'liked' : 'all';
  bool get _focused => widget.authorId != null || widget.postId != null || widget.savedOnly || widget.likedOnly;
  String? _type;
  int _page = 1, _generation = 0;
  final _commentRefreshVersions = <String,int>{};
  late final SocialRefresh _live;
  int _liveVersion = 0;
  bool _loading = false, _hasMore = false, _failed = false, _mutating = false;
  bool get _current => mounted && identical(authSession.user, _owner);

  @override
  void initState() {
    super.initState();
    _load();
    if (widget.postId != null) { _expandedComments.add(widget.postId!); }
    _live = SocialRefresh(canRefresh: () => _current && TickerMode.valuesOf(context).enabled &&
      !_loading && !_mutating && _posts.isNotEmpty, refresh: _refreshVisiblePosts);
  }
  @override
  void dispose() { _live.dispose(); _scrollController.dispose(); _query.dispose(); super.dispose(); }

  Future<void> _refreshVisiblePosts() async {
    final generation = _generation, version = _liveVersion;
    final pages = _page;
    final scope = _scope, type = _type, query = _query.text.trim();
    final fresh = <Object?,Map<String,dynamic>>{};
    bool valid() => _current && generation == _generation && version == _liveVersion &&
      !_loading && !_mutating;
    for (var page = 1; page <= pages; page++) {
      final response = await _repo.feed(scope:scope,type:type,query:query,page:page,
        authorId:widget.authorId,postId:widget.postId);
      if (!valid()) return;
      for (final row in communityItems(response)) { fresh[row['id']] = row; }
      if (response['hasMore'] != true) break;
    }
    // A newly published post can push an existing card off the fetched pages.
    // Refresh a bounded number of those cards by identity without moving them.
    for (final row in _posts.where((row)=>!fresh.containsKey(row['id'])).take(8)) {
      final response=await _repo.feed(postId:row['id'] as String);
      if (!valid()) return;
      for (final item in communityItems(response)) { fresh[item['id']]=item; }
    }
    if (!valid()) return;
    setState(() {
      // Keep the original cards, ordering, keys, scroll position and editors.
      for (final row in _posts) {
        final latest = fresh[row['id']];
        if (latest == null) continue;
        for (final key in ['reactionCount','reactingPeopleCount','myReactions',
          'commentCount','recentComments','acceptedCommentId']) {
          if (latest.containsKey(key)) { row[key] = latest[key]; }
        }
      }
    });
  }

  Future<void> _load({bool more = false, bool preserve = false}) async {
    if (!_current || (more && (_loading || !_hasMore))) return;
    final generation = ++_generation;
    final page = more ? _page + 1 : 1;
    setState(() { _loading = true; _failed = false; if (!more && !preserve) { _posts.clear(); _hasMore = false; } });
    try {
      final response = await _repo.feed(scope: _scope, type: _type, query: _query.text.trim(), page: page, authorId: widget.authorId, postId: widget.postId);
      if (!_current || generation != _generation) return;
      final rows = communityItems(response);
      setState(() {
        if (!more) { _posts.clear(); }
        final ids = _posts.map((p) => p['id']).toSet();
        _posts.addAll(rows.where((p) => ids.add(p['id'])));
        _page = page; _hasMore = response['hasMore'] == true;
      });
    } catch (_) {
      if (_current && generation == _generation) setState(() => _failed = true);
    } finally {
      if (_current && generation == _generation) setState(() => _loading = false);
    }
  }

  Future<void> _follow(String id, bool active) async {
    if (_mutating || !_current) return;
    setState(() { _liveVersion++; _mutating = true; });
    try {
      await _repo.follow(id, active);
      if (!_current) return;
      await _load();
    } catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  void _openTag(String tag) {
    if (_mutating) { return; }
    if (_focused) {
      openCommunityView(context, query: '#$tag');
      return;
    }
    _query.text = '#$tag';
    setState(() { _scope = 'all'; _type = null; });
    _load();
  }

  Future<void> _mention(String username) async {
    try {
      final members = await const ProfileIdentityRepository().search('@$username');
      if (!mounted || !identical(authSession.user, _owner)) return;
      final match = members.where((m) => m.username.toLowerCase() == username.toLowerCase()).firstOrNull;
      if (match != null) {
        widget.onOpenProfile?.call(match.id);
      } else {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context, 'Member not found'))));
      }
    } catch (_) { _error(); }
  }

  Future<void> _openReference(Map<String, dynamic> reference) async {
    try { await widget.onOpenReference?.call(reference['kind'] as String, reference['id'] as String); }
    catch (_) { _error(); }
  }

  Future<void> _removeAttachment(String postId, String id) async {
    if (_mutating || !_current) return;
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(_tr(ctx, 'Remove attachment?')), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr(ctx, 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_tr(ctx, 'Delete'))),
      ]));
    if (!_current || confirm != true || _mutating) return;
    setState(() { _liveVersion++; _mutating = true; });
    try { await _repo.removeAttachment(postId, id); if (_current) await _load(); }
    catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  Future<void> _block(String id) async {
    if (_mutating) return;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(_tr(ctx, 'Block this member?')),
      content: Text(ctx.isArabic ? 'لن تظهر منشوراتكما لبعضكما في المجتمع، وستلغى المتابعة بينكما.' :
        'Your community posts will be hidden from each other and mutual follows will be removed.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr(ctx, 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_tr(ctx, 'Block'))),
      ]));
    if (!_current || confirmed != true || _mutating) return;
    setState(() { _liveVersion++; _mutating = true; });
    try {
      await _repo.block(id, true);
      if (_current) await _load();
    } catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  Future<void> _sendPost(String id) async {
    final sent = await showDialog<bool>(context: context, barrierDismissible:false,builder: (_) => CommunitySendPostDialog(postId: id));
    if (!mounted || !_current || sent != true) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context, 'Post sent'))));
  }

  void _error() {
    if (_current) {
      soundService.play(EngiSound.error);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(_tr(context, 'Unable to complete this action. Please retry.'))));
    }
  }

  Future<void> _compose([Map<String, dynamic>? post, String? shortcut]) async {
    if (_mutating || !_current) return;
    final changed = await showDialog<bool>(context: context, barrierDismissible:false, builder: (_) =>
      _Composer(repository: _repo, post: post, shortcut: shortcut, avatarUrl: widget.avatarUrl, authorName: _owner?.name ?? 'EngiBridge'));
    if (changed == true && _current) {
      soundService.play(EngiSound.success);
      if (post == null) { _query.clear(); setState(() { _scope = 'all'; _type = null; }); }
      await _load();
    }
  }

  Future<void> _delete(String id) async {
    if (_mutating) return;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(_tr(ctx, 'Delete post?')), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr(ctx, 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_tr(ctx, 'Delete'))),
      ]));
    if (!_current || confirmed != true || _mutating) return;
    setState(() { _liveVersion++; _mutating = true; });
    try { await _repo.remove(id); if (_current) await _load(); }
    catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  Future<void> _react(Map<String, dynamic> post, String type) async {
    if (_mutating || _loading || !_current) return;
    final before = List<String>.from(post['myReactions'] as List? ?? []);
    final active = !before.contains(type);
    final after = [...before];
    if (active) { after.add(type); } else { after.remove(type); }
    final count = post['reactionCount'] as int? ?? 0;
    final people = post['reactingPeopleCount'] as int?;
    final change = (after.contains('LIKE') ? 1 : 0) - (before.contains('LIKE') ? 1 : 0);
    setState(() {
      _liveVersion++; _mutating = true;
      post['myReactions'] = after;
      if (type != 'SAVE') {
        post['reactionCount'] = (count + (active ? 1 : -1)).clamp(0, 2147483647);
        if (people != null) {
          post['reactingPeopleCount'] = (people + change).clamp(0, 2147483647);
        }
      }
    });
    try {
      await _repo.react(post['id'] as String, type, active);
      if (active) { soundService.play(EngiSound.interaction); }
      if (_current && !active && ((type == 'SAVE' && _scope == 'saved') || (type == 'LIKE' && _scope == 'liked'))) {
        setState(() {
          _posts.removeWhere((item) => item['id'] == post['id']);
          _expandedComments.remove(post['id']);
        });
        await _load(preserve: true);
      }
    } catch (_) {
      if (_current) {
        setState(() {
          post['myReactions'] = before;
          post['reactionCount'] = count;
          post['reactingPeopleCount'] = people;
        });
        _error();
      }
    } finally { if (_current) setState(() => _mutating = false); }
  }

  Future<void> _refreshPost(String id) async {
    if (!_current) { return; }
    _liveVersion++;
    final generation = _generation;
    final version = (_commentRefreshVersions[id] ?? 0) + 1;
    _commentRefreshVersions[id] = version;
    try {
      final response = await _repo.feed(postId: id);
      if (!_current || generation != _generation || _commentRefreshVersions[id] != version) return;
      final rows = communityItems(response);
      final index = _posts.indexWhere((p) => p['id'] == id);
      if (index < 0) return;
      setState(() {
        if (rows.isEmpty) { _posts.removeAt(index); } else {
          // A discussion refresh must never overwrite a newer optimistic like/save.
          final target = _posts[index];
          for (final field in ['commentCount','recentComments','acceptedCommentId']) {
            target[field] = rows.first[field];
          }
        }
      });
    } catch (_) { _error(); }
  }

  Future<void> _showLikes(String id) async {
    await showDialog<void>(context: context, builder: (_) => CommunityLikesDialog(
      repository: _repo, postId: id,
      onOpenProfile: (memberId) => Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: memberId))),
    ));
  }

  void _comments(Map<String, dynamic> post) {
    final id = post['id'] as String;
    setState(() { if (!_expandedComments.add(id)) { _expandedComments.remove(id); } });
  }

  Widget _post(Map<String, dynamic> post) {
    final theme = Theme.of(context);
    final authorData = Map<String, dynamic>.from(post['author'] as Map);
    final author = ChatParticipant.fromJson(authorData);
    final date = DateTime.tryParse(post['createdAt'] as String)?.toLocal();
    final reactions = List<String>.from(post['myReactions'] as List? ?? []);
    final mine = author.id == _owner?.id;
    final tags = List<String>.from(post['tags'] as List? ?? []);
    final attachments = (post['attachments'] as List? ?? []).map((x) => Map<String, dynamic>.from(x as Map)).toList();
    final reference = post['reference'] as Map<String, dynamic>?;
    final expanded = _expandedComments.contains(post['id']);
    Widget action(String label, IconData icon, String type) => _CommunityAction(
      label: _tr(context, label), icon: icon, selected: reactions.contains(type),
      onTap: _mutating || _loading ? null : () => _react(post, type));
    return _CommunitySurface(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          InkWell(onTap: widget.onOpenProfile == null ? null : () => widget.onOpenProfile!(author.id),
            child: ProfileAvatar(name: author.name, url: author.avatarUrl, radius: 23)),
          const SizedBox(width: 12),
          Expanded(child: InkWell(onTap: widget.onOpenProfile == null ? null : () => widget.onOpenProfile!(author.id),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(author.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text([if (author.username.isNotEmpty) '@${author.username}',
                if ((authorData['major'] as String? ?? '').isNotEmpty) authorData['major'] as String,
                if (date != null) notificationAge(date, DateTime.now(), arabic: context.isArabic)].join(' · '),
                style: theme.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            ]))),
          if (!mine) PopupMenuButton<String>(enabled: !_mutating,onSelected: (value) {
            if (value == 'report') {
              _reportContent(context, _repo, 'posts', post['id'] as String);
            } else if (value == 'follow') {
              _follow(author.id, post['followingAuthor'] != true);
            } else { _block(author.id); }
          }, itemBuilder: (ctx) => [
            PopupMenuItem(value: 'follow', child: Text(_tr(ctx, post['followingAuthor'] == true ? 'Unfollow' : 'Follow'))),
            PopupMenuItem(value: 'report', child: Text(_tr(ctx, 'Report post'))),
            PopupMenuItem(value: 'block', child: Text(_tr(ctx, 'Block member'))),
          ]),
          if (mine) PopupMenuButton<String>(onSelected: (value) {
            if (value == 'edit') { _compose(post); } else { _delete(post['id'] as String); }
          }, itemBuilder: (ctx) => [
            PopupMenuItem(value: 'edit', child: Text(_tr(ctx, 'Edit'))),
            PopupMenuItem(value: 'delete', child: Text(_tr(ctx, 'Delete'))),
          ]),
        ]),
        const SizedBox(height: 12),
        if (post['type'] != null && post['type'] != 'GENERAL') ...[
        Wrap(spacing: 8, runSpacing: 6, children: [
          _CommunityTag(icon: _typeIcon(post['type'] as String?),
            label: _tr(context, _types[post['type']] ?? 'General post')),
          if (post['type'] == 'QUESTION' && post['acceptedCommentId'] != null)
            _CommunityTag(icon: Icons.check_circle_outline, label: _tr(context, 'Solved')),
        ]),
        const SizedBox(height: 8),
        ],
        if ((post['body'] as String).isNotEmpty)
          _LinkedBody(body: post['body'] as String, tags: tags, onTag: _openTag, onMention: _mention),
        if (reference != null) ...[
          const SizedBox(height: 14),
          _SharedReferenceCard(reference: reference, onTap: widget.onOpenReference == null ? null : () => _openReference(reference)),
        ],
        if (attachments.isNotEmpty) ...[
          const SizedBox(height: 14),
          if (attachments.any((file) => file['mime'] == 'image/webp'))
            _CommunityGallery(key: ValueKey('gallery-${post['id']}'), repository: _repo,
              postId: post['id'] as String, files: attachments.where((file) => file['mime'] == 'image/webp').toList()),
          for (final file in attachments)
            if (file['mime'] != 'image/webp' || (mine && (post['body'] as String).isNotEmpty))
              _AttachmentTile(key: ValueKey(file['id']), repository: _repo, postId: post['id'] as String, file: file,
                onRemove: mine && (post['body'] as String).isNotEmpty && !_mutating
                  ? () => _removeAttachment(post['id'] as String, file['id'] as String) : null),
        ],
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Align(alignment: AlignmentDirectional.centerStart,child: TextButton.icon(
            onPressed: _mutating || _loading || (post['reactionCount'] as int? ?? 0)==0 ? null : () => _showLikes(post['id'] as String),
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              foregroundColor: theme.colorScheme.onSurfaceVariant, disabledForegroundColor: theme.colorScheme.onSurfaceVariant),
            icon: Icon((post['reactionCount'] as int? ?? 0)>0 ? Icons.favorite : Icons.favorite_border,
              size: 15, color: theme.colorScheme.secondary),
            label: Text(communityLikeCount(post['reactionCount'] as int? ?? 0, arabic: context.isArabic),
              style: theme.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          ))),
          const SizedBox(width: 8),
          TextButton(onPressed: () => _comments(post), child: Text(communityCommentCount(post['commentCount'] as int? ?? 0, arabic: context.isArabic))),
        ]),
        const Divider(height: 1),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, constraints) {
          final actions = <Widget>[
            action('Like', reactions.contains('LIKE') ? Icons.favorite : Icons.favorite_border, 'LIKE'),
            _CommunityAction(onTap: () => _comments(post), selected:expanded, icon: Icons.chat_bubble_outline, label: _tr(context, 'Comment')),
            action('Save', reactions.contains('SAVE') ? Icons.bookmark : Icons.bookmark_border, 'SAVE'),
            _CommunityAction(onTap: () => _sendPost(post['id'] as String), icon: Icons.send_outlined, label: _tr(context, 'Send')),
          ];
          return constraints.maxWidth >= 400
            ? Row(children: [for (final item in actions) Expanded(child:item)])
            : Wrap(spacing:4,runSpacing:4,children:actions);
        }),
        AnimatedSize(duration: const Duration(milliseconds: 220),curve: Curves.easeInOut,
          alignment: Alignment.topCenter,child: expanded ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,children:[
              const SizedBox(height: 8),
              _Comments(key: ValueKey('comments-${post['id']}'),repository:_repo,postId:post['id'] as String,
                viewer:_owner?.id,canAccept:post['type']=='QUESTION' && mine,
                focusCommentId:widget.postId == post['id'] ? widget.focusCommentId : null,
                onChanged:() => _refreshPost(post['id'] as String)),
            ]) : const SizedBox(width: double.infinity)),

      ]));
  }

  Widget _composerCard() => _CommunitySurface(padding: const EdgeInsets.fromLTRB(14,12,14,6),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,children: [
      Row(children:[
        ProfileAvatar(name:_owner?.name ?? 'EngiBridge',url:widget.avatarUrl,radius:20),
        const SizedBox(width:10),
        Expanded(child: Material(color:Color.alphaBlend(Theme.of(context).colorScheme.onSurface.withValues(alpha:.045),Theme.of(context).colorScheme.surface),
          shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24),side:BorderSide(color:Theme.of(context).colorScheme.outline.withValues(alpha:.32))),
          clipBehavior:Clip.antiAlias,child:InkWell(onTap:_mutating?null:() => _compose(),
            child:Padding(padding:const EdgeInsets.symmetric(horizontal:16,vertical:12),
              child:Row(children:[
                Expanded(child:Text(_tr(context,'Share a question, idea or update…'),style:Theme.of(context).textTheme.bodyMedium?.copyWith(color:Theme.of(context).colorScheme.onSurfaceVariant))),
                const SizedBox(width:8),Icon(Icons.edit_outlined,size:18,color:Theme.of(context).colorScheme.secondary),
              ]))))),
      ]),
      const SizedBox(height:4),
      Wrap(spacing:6,runSpacing:2,alignment:WrapAlignment.spaceAround,children:[
        _CommunityAction(icon:Icons.photo_library_outlined,label:_tr(context,'Photo'),onTap:() => _compose(null,'photo')),
        _CommunityAction(icon:Icons.attach_file,label:_tr(context,'File'),onTap:() => _compose(null,'file')),
        _CommunityAction(icon:Icons.account_tree_outlined,label:_tr(context,'Share project'),onTap:() => _compose(null,'project')),
        _CommunityAction(icon:Icons.help_outline,label:_tr(context,'Ask a question'),onTap:() => _compose(null,'question')),
      ]),
    ]));

  Widget _filters() => LayoutBuilder(builder:(context,constraints) {
    final theme = Theme.of(context);
    final tabs = [
      for (final pair in const {'all':'Latest','forYou':'For you','following':'Following'}.entries)
        Semantics(selected:_scope == pair.key,child:TextButton(onPressed:_mutating ? null : () {
          if (_scope == pair.key) { return; }
          setState(() => _scope = pair.key); _load();
        },style:TextButton.styleFrom(
          foregroundColor:_scope == pair.key ? theme.colorScheme.secondary : theme.colorScheme.onSurfaceVariant,
          padding:const EdgeInsets.symmetric(horizontal:12,vertical:10)),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            Text(_tr(context,pair.value),style:TextStyle(fontWeight:_scope == pair.key ? FontWeight.w700 : FontWeight.w500)),
            const SizedBox(height:5),
            AnimatedContainer(duration:const Duration(milliseconds:160),height:2,width:_scope == pair.key ? 26 : 0,
              decoration:BoxDecoration(color:theme.colorScheme.secondary,borderRadius:BorderRadius.circular(2))),
          ]))),
    ];
    return Row(children:[
      Expanded(child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:tabs))),
      PopupMenuButton<String>(enabled:!_mutating,tooltip:_tr(context,'All types'),onSelected:(value) {
        setState(() => _type = value == 'ALL' ? null : value); _load();
      },itemBuilder:(ctx)=>[
        CheckedPopupMenuItem(value:'ALL',checked:_type == null,child:Text(_tr(ctx,'All types'))),
        for(final pair in _types.entries) CheckedPopupMenuItem(value:pair.key,checked:_type == pair.key,child:Text(_tr(ctx,pair.value))),
      ],child:Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:8),child:Row(mainAxisSize:MainAxisSize.min,children:[
        Icon(Icons.tune,size:19,color:_type == null ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.secondary),
        if (constraints.maxWidth >= 550) ...[const SizedBox(width:6),Text(_tr(context,_types[_type] ?? 'All types'))],
      ]))),
    ]);
  });

  Widget _feedHeader() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (!_focused) ...[
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: EngiSectionHeading(title: 'Community', subtitle: 'Connect with engineers, discover their work, and build together.')),
        IconButton(tooltip: _tr(context, 'Refresh feed'), onPressed: _loading || _mutating ? null : () {
          _load(preserve: true);
        }, icon: const Icon(Icons.refresh)),
      ]),
      const SizedBox(height: 14),
      _composerCard(),
      const SizedBox(height: 6),
      _filters(),
      if (_query.text.isNotEmpty) Align(alignment:AlignmentDirectional.centerStart,child:InputChip(label:Text(_query.text),onDeleted:_mutating ? null : () { _query.clear(); _load(); })),
      const SizedBox(height: 8),
    ],
    if (_loading) const LinearProgressIndicator(minHeight: 2),
    if (_failed) TextButton(onPressed: _mutating ? null : () => _load(preserve: _posts.isNotEmpty), child: Text(_tr(context, 'Unable to load. Retry'))),
    if (!_loading && !_failed && _posts.isEmpty) _CommunitySurface(child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(children: [
        Icon(_scope == 'following' ? Icons.group_outlined : widget.savedOnly ? Icons.bookmark_outline : widget.likedOnly ? Icons.favorite_border : Icons.forum_outlined, size: 38, color: Theme.of(context).colorScheme.secondary),
        const SizedBox(height: 10),
        Text(_tr(context, _scope == 'following' ? 'No posts from people you follow yet' : widget.savedOnly ? 'No saved posts yet' : widget.likedOnly ? 'No liked posts yet' : 'No matching posts yet'), textAlign:TextAlign.center,style: Theme.of(context).textTheme.titleMedium),
        if (!_focused && _scope == 'following') ...[
          const SizedBox(height:6),
          Text(_tr(context,'Find engineers to follow, or explore the latest posts.'),textAlign:TextAlign.center),
          const SizedBox(height:14),
          Wrap(alignment:WrapAlignment.center,spacing:8,runSpacing:8,children:[
            if(widget.onFindPeople != null) FilledButton.icon(onPressed:widget.onFindPeople,icon:const Icon(Icons.person_search_outlined),label:Text(_tr(context,'Find members'))),
            TextButton(onPressed:() {setState(() {_scope='all';_type=null;_query.clear();}); _load();},child:Text(_tr(context,'Explore latest posts'))),
          ]),
        ] else if (!_focused) ...[
          const SizedBox(height: 6),
          Text(_tr(context, 'Share what you are building, learning or exploring.'), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: () => _compose(), icon: const Icon(Icons.edit_outlined), label: Text(_tr(context, 'Create post'))),
        ],
      ]))),
  ]);

  Widget _feedList(EdgeInsets padding) => ListView.builder(
    controller: _scrollController, primary: false, padding: padding, itemCount: _posts.length + 2,
    findChildIndexCallback: (key) {
      if (key is! ValueKey) return null;
      final index = _posts.indexWhere((post) => post['id'] == key.value);
      return index < 0 ? null : index + 1;
    },
    itemBuilder: (context, index) {
      if (index == 0) return _feedHeader();
      if (index == _posts.length + 1) {
        return _hasMore ? OutlinedButton(onPressed: _loading || _mutating ? null : () => _load(more: true),
          child: Text(_tr(context, 'Load more'))) : const SizedBox.shrink();
      }
      final post = _posts[index - 1];
      return Padding(key: ValueKey(post['id']), padding: const EdgeInsets.only(bottom: 14), child: _post(post));
    });

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, viewport) {
    final inset = EngiContent.insetFor(viewport.maxWidth);
    // The scroll viewport fills the workspace; only its content is centered.
    final centerInset = (viewport.maxWidth - 820) / 2;
    final horizontal = centerInset > inset ? centerInset : inset;
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(
        controller: _scrollController,
        scrollbarOrientation: ScrollbarOrientation.right,
        child: _feedList(EdgeInsets.fromLTRB(horizontal, inset, horizontal, 24)),
      ),
    );

  });

}

Future<void> openCommunityView(BuildContext context, {String? authorId, String? postId, String? focusCommentId, String query = '', bool savedOnly = false, bool likedOnly = false}) =>
  Navigator.of(context).push<void>(MaterialPageRoute(builder: (routeContext) => Scaffold(
    appBar: AppBar(title: Text(_tr(routeContext, savedOnly ? 'Saved posts' : likedOnly ? 'Liked posts' : postId != null ? 'Community post' : authorId != null ? 'Member posts' : 'Community'))),
    body: CommunityScreen(authorId: authorId, postId: postId, focusCommentId:focusCommentId, initialQuery: query, savedOnly: savedOnly, likedOnly: likedOnly,
      onFindPeople: null, onProjects: null,
      onOpenProfile: (id) => Navigator.of(routeContext).push<void>(MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: id))),
      onOpenReference: (kind, id) async {
        if (kind == 'PROJECT') {
          const repository = HardwareProjectsRepository();
          final project = await repository.detail(id);
          if (!routeContext.mounted) return;
          await Navigator.of(routeContext).push<void>(MaterialPageRoute(builder: (_) => HardwareProjectOverview(repository: repository, project: project, mine: false, backLabel: 'Back to post')));
        } else {
          await Navigator.of(routeContext).push<void>(MaterialPageRoute(builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Marketplace product')), body: ComponentsScreen(initialComponentId: kind == 'LISTING' ? 'listing:$id' : id))));
        }
      }))));

class CommunityLikesDialog extends StatefulWidget {
  const CommunityLikesDialog({super.key, required this.repository, required this.postId, this.onOpenProfile});
  final CommunityRepository repository;
  final String postId;
  final ValueChanged<String>? onOpenProfile;
  @override
  State<CommunityLikesDialog> createState() => _CommunityLikesDialogState();
}

class _CommunityLikesDialogState extends State<CommunityLikesDialog> {
  final _owner = authSession.user;
  final _rows = <ChatParticipant>[];
  bool _loading = false, _failed = false, _more = false;
  int _page = 0;
  bool get _current => mounted && identical(authSession.user, _owner);
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (!_current || _loading) return;
    setState(() { _loading = true; _failed = false; });
    try {
      final result = await widget.repository.likes(widget.postId, page: _page + 1);
      if (!_current) return;
      final people = communityItems(result).map(ChatParticipant.fromJson);
      setState(() {
        final seen = _rows.map((p) => p.id).toSet();
        _rows.addAll(people.where((p) => seen.add(p.id)));
        _page++;
        _more = result['hasMore'] == true;
      });
    } catch (_) { if (_current) setState(() => _failed = true); }
    finally { if (_current) setState(() => _loading = false); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Row(children: [
      Icon(Icons.favorite, color: Theme.of(context).colorScheme.secondary),
      const SizedBox(width: 10),
      Expanded(child: Text(_tr(context, 'Likes'))),
      IconButton(tooltip: _tr(context, 'Close'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
    ]),
    content: SizedBox(width: 400, height: (MediaQuery.sizeOf(context).height * .42).clamp(160.0, 340.0).toDouble(),
      child: Column(children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(child: ListView(children: [
          if (!_loading && !_failed && _rows.isEmpty)
            Padding(padding: const EdgeInsets.all(16), child: Text(_tr(context, 'No likes yet'), textAlign: TextAlign.center)),
          for (final p in _rows) ListTile(
            leading: ProfileAvatar(name: p.name, url: p.avatarUrl, radius: 20),
            title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: p.username.isEmpty ? null : Text('@${p.username}', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: widget.onOpenProfile == null ? null : const Icon(Icons.chevron_right),
            onTap: widget.onOpenProfile == null ? null : () => widget.onOpenProfile!(p.id)),
          if (_failed) TextButton(onPressed: _load, child: Text(_tr(context, 'Unable to load. Retry'))),
          if (_more && !_failed) TextButton(onPressed: _loading ? null : _load, child: Text(_tr(context, 'Load more'))),
        ])),
      ])),
  );
}

Future<bool?> shareProjectToCommunity(BuildContext context, String projectId, String title) async {
  final viewer = authSession.user;
  if (viewer == null) return null;
  String? avatar;
  try { avatar = (await const ProfileIdentityRepository().mine()).avatarUrl; } catch (_) { /* Avatar is optional. */ }
  if (!context.mounted || !identical(authSession.user, viewer)) return null;
  return showDialog<bool>(context: context, barrierDismissible: false, builder: (_) => _Composer(
    repository: CommunityRepository(), authorName: viewer.name, avatarUrl: avatar,
    initialReference: {'kind': 'PROJECT', 'id': projectId, 'title': title}));
}

class CommunitySendPostDialog extends StatefulWidget {
  const CommunitySendPostDialog({super.key,required this.postId,this.repository,this.project = false});
  final String postId;
  final bool project;
  final MessagingRepository? repository;
  @override
  State<CommunitySendPostDialog> createState() => _SendPostState();
}
class _SendPostState extends State<CommunitySendPostDialog> {
  late final _repo = widget.repository ?? MessagingRepository();
  final _owner=authSession.user;
  final _query=TextEditingController();
  final _selected=<String,ChatParticipant>{};
  final _keys=<String,String>{};
  final _sent=<String>{};
  List<ChatParticipant> _people=[];
  Timer? _debounce;
  int _version=0;
  bool _busy=false,_loading=true,_failed=false,_sendFailed=false;
  bool get _current=>mounted && identical(authSession.user,_owner);
  @override
  void initState(){super.initState();_search();}
  @override
  void dispose(){_debounce?.cancel();_query.dispose();super.dispose();}
  void _changed(String value){
    _debounce?.cancel();
    _version++;
    setState((){_people=[];_failed=false;_loading=value.trim()!='@';});
    if(value.trim()=='@') return;
    _debounce=Timer(const Duration(milliseconds:300),_search);
  }
  Future<void> _search() async {
    if(_busy||!_current) return;
    _debounce?.cancel();
    final query=_query.text.trim();
    final version=++_version;
    if(query=='@'){
      setState((){_people=[];_loading=false;_failed=false;});return;
    }
    setState((){_loading=true;_failed=false;});
    try{
      final List<ChatParticipant> results;
      if(query.isEmpty){
        final page=await _repo.inbox();
        final viewer=_owner?.id;
        results=viewer==null?[]:page.items.map((chat)=>chat.otherParticipant(viewer)).toList();
      }else{
        results=await _repo.searchRecipients(query);
      }
      if(_current&&version==_version) setState(()=>_people={for(final p in results)p.id:p}.values.toList());
    }catch(_){if(_current&&version==_version) setState(()=>_failed=true);}
    finally{if(_current&&version==_version) setState(()=>_loading=false);}
  }
  Future<void> _send() async{
    if(_busy||_selected.isEmpty||!_current)return;
    _debounce?.cancel();
    _version++;
    setState((){_busy=true;_loading=false;_sendFailed=false;});
    final pending=_selected.values.toList();
    for(final person in pending){
      if(!_current)return;
      try{
        final key=_keys.putIfAbsent(person.id,newClientMessageId);
        final chat=await _repo.open(person.id);
        if(!_current)return;
        await _repo.sendText(chat.id,clientMessageId:key,body:widget.project ? 'engibridge:project:${widget.postId}' : communityPostMessage(widget.postId));
        if(!_current)return;
        setState((){_sent.add(person.id);_selected.remove(person.id);});
      }catch(_){if(_current)setState(()=>_sendFailed=true);}
    }
    if(!mounted || !identical(authSession.user,_owner))return;
    if(_selected.isEmpty){Navigator.pop(context,true);return;}
    setState(()=>_busy=false);
  }
  void _close(){if(!_busy)Navigator.pop(context,false);}
  @override
  Widget build(BuildContext context)=>PopScope(canPop:!_busy,child:AlertDialog(
    title:Row(children:[Expanded(child:Text(widget.project ? (context.isArabic ? 'إرسال المشروع' : 'Send project') : _tr(context,'Send post'))),
      IconButton(tooltip:_tr(context,'Close'),onPressed:_busy?null:_close,icon:const Icon(Icons.close))]),
    content:SizedBox(width:440,height:(MediaQuery.sizeOf(context).height*.48).clamp(180.0,360.0).toDouble(),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        TextField(controller:_query,enabled:!_busy,maxLength:80,onChanged:_changed,onSubmitted:(_)=>_search(),
          decoration:InputDecoration(counterText:'',hintText:_tr(context,'Search recipients'),prefixIcon:const Icon(Icons.search),
            suffixIcon:_query.text.isEmpty?null:IconButton(onPressed:_busy?null:(){_query.clear();_changed('');},icon:const Icon(Icons.close)))),
        if(_loading)const LinearProgressIndicator(minHeight:2),
        if(_selected.isNotEmpty) Padding(padding:const EdgeInsets.only(top:8),child:SingleChildScrollView(scrollDirection:Axis.horizontal,
          child:Row(children:[for(final p in _selected.values) Padding(padding:const EdgeInsetsDirectional.only(end:6),child:InputChip(
            label:Text(p.name),onDeleted:_busy?null:()=>setState(()=>_selected.remove(p.id))))]))),
        if(_sent.isNotEmpty)Text('${_tr(context,'Sent')}: ${_sent.length}',style:Theme.of(context).textTheme.labelMedium),
        if(_sendFailed)Text(_tr(context,'Some recipients could not receive the post. Retry to send only to the remaining recipients.'),style:Theme.of(context).textTheme.bodySmall),
        Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text(_tr(context,_query.text.trim().isEmpty?'Recent conversations':'Search results'),style:Theme.of(context).textTheme.labelLarge)),
        Expanded(child:_failed?Center(child:TextButton(onPressed:_busy?null:_search,child:Text(_tr(context,'Unable to load. Retry')))):
          !_loading&&_people.isEmpty?Center(child:Text(_tr(context,_query.text.trim().isEmpty?'No recent conversations. Search for a member.':_query.text.trim()=='@'?'Enter a username after @':'No matching members'),textAlign:TextAlign.center)):
          ListView.builder(itemCount:_people.length,itemBuilder:(context,index){
            final p=_people[index];
            final sent=_sent.contains(p.id);
            final selected=_selected.containsKey(p.id);
            return ListTile(dense:true,selected:selected,leading:ProfileAvatar(name:p.name,url:p.avatarUrl,radius:19),
              title:Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis),
              subtitle:p.username.isEmpty?null:Text('@${p.username}',maxLines:1,overflow:TextOverflow.ellipsis),
              trailing:Icon(sent?Icons.done_all:selected?Icons.check_circle:Icons.radio_button_unchecked,color:sent||selected?Theme.of(context).colorScheme.secondary:null),
              onTap:_busy||sent?null:()=>setState((){if(selected){_selected.remove(p.id);}else{_selected[p.id]=p;}}));
          })),
      ])),
    actions:[SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_busy||_selected.isEmpty?null:_send,
      icon:_busy?const SizedBox.square(dimension:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send_outlined),
      label:Text(_selected.isEmpty?_tr(context,'Send'):'${_tr(context,'Send')} (${_selected.length})')))],
  ));
}

const _referenceKinds = {'PROJECT':'Project', 'COMPONENT':'Component', 'LISTING':'Listing'};
const _imageExtensions = ['jpg','jpeg','png','webp'];
const _extensions = [..._imageExtensions,'pdf','txt','md','c','h','cpp','hpp','py','java','ino','v','sv','vhd','vhdl','js','ts','json','csv','sql','dart','kicad_sch','kicad_pcb'];

class _LinkedBody extends StatefulWidget {
  const _LinkedBody({required this.body, required this.tags, required this.onTag, required this.onMention});
  final String body;
  final List<String> tags;
  final ValueChanged<String> onTag, onMention;
  @override
  State<_LinkedBody> createState() => _LinkedBodyState();
}
class _LinkedBodyState extends State<_LinkedBody> {
  final _links = <TapGestureRecognizer>[];
  @override
  void dispose() { for (final link in _links) { link.dispose(); } super.dispose(); }
  @override
  Widget build(BuildContext context) {
    for (final link in _links) { link.dispose(); }
    _links.clear();
    final tags = [...widget.tags]..sort((a,b) => b.length.compareTo(a.length));
    final pattern = RegExp([
      if (tags.isNotEmpty) '#(?:${tags.map(RegExp.escape).join('|')})',
      r'@[a-z0-9][a-z0-9._]{2,39}',
    ].join('|'), caseSensitive: false);
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in pattern.allMatches(widget.body)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: widget.body.substring(cursor, match.start)));
      }
      final token = match.group(0)!;
      final link = TapGestureRecognizer()..onTap = () {
        if (token.startsWith('#')) { widget.onTag(token.substring(1).toLowerCase()); }
        else { widget.onMention(token.substring(1)); }
      };
      _links.add(link);
      spans.add(TextSpan(text: token, recognizer: link,
        style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w600)));
      cursor = match.end;
    }
    spans.add(TextSpan(text: widget.body.substring(cursor)));
    return SelectableText.rich(TextSpan(style: Theme.of(context).textTheme.bodyLarge, children: spans));
  }
}

class _AttachmentTile extends StatefulWidget {
  const _AttachmentTile({super.key, required this.repository, required this.postId, required this.file, this.onRemove});
  final CommunityRepository repository;
  final String postId;
  final Map<String, dynamic> file;
  final VoidCallback? onRemove;
  @override
  State<_AttachmentTile> createState() => _AttachmentTileState();
}
class _AttachmentTileState extends State<_AttachmentTile> {
  bool _busy = false;
  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await widget.repository.attachment(widget.postId, widget.file['id'] as String);
      if (!mounted) return;
      await saveCommunityFile(bytes, _attachmentName(widget.file), widget.file['mime'] as String);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context, 'Unable to complete this action. Please retry.'))));
      }
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pdf = widget.file['mime'] == 'application/pdf';
    return Padding(padding: const EdgeInsets.only(top: 8), child: Container(
      decoration: BoxDecoration(color:theme.colorScheme.surfaceContainerHighest.withValues(alpha:.30),borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: _CommunityIcon(icon: pdf ? Icons.picture_as_pdf_outlined : Icons.insert_drive_file_outlined),
        title: Text(_attachmentName(widget.file), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${pdf ? _tr(context, 'PDF document') : _tr(context, 'File')} · ${((widget.file['size'] as int) / 1024).ceil()} KB'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: _tr(context, 'Download'), onPressed: _busy ? null : _download,
            icon: _busy ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_outlined)),
          if (widget.onRemove != null) IconButton(tooltip: _tr(context, 'Delete'), onPressed: widget.onRemove, icon: const Icon(Icons.close)),
        ]))));
  }
}

class _ReferencePicker extends StatefulWidget {
  const _ReferencePicker({required this.repository});
  final CommunityRepository repository;
  @override
  State<_ReferencePicker> createState() => _ReferencePickerState();
}
class _ReferencePickerState extends State<_ReferencePicker> {
  final _query = TextEditingController();
  String _kind = 'PROJECT';
  bool _loading = false, _failed = false;
  List<Map<String, dynamic>> _items = [];
  int _version = 0;
  @override
  void dispose() { _query.dispose(); super.dispose(); }
  Future<void> _search() async {
    final version = ++_version;
    setState(() { _loading = true; _failed = false; _items = []; });
    try {
      final items = await widget.repository.references(_kind, _query.text.trim());
      if (mounted && version == _version) setState(() => _items = items);
    } catch (_) { if (mounted && version == _version) setState(() => _failed = true); }
    finally { if (mounted && version == _version) setState(() => _loading = false); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context, 'Choose item')),
    content: SizedBox(width: 480, height: 360, child: Column(children: [
      DropdownButtonFormField<String>(initialValue: _kind, isExpanded: true,
        items: _referenceKinds.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(_tr(context, e.value)))).toList(),
        onChanged: (value) { setState(() => _kind = value ?? 'PROJECT'); _search(); }),
      const SizedBox(height: 10),
      TextField(controller: _query, maxLength: 100, onSubmitted: (_) => _search(),
        decoration: InputDecoration(counterText: '', hintText: _tr(context, 'Search'),
          suffixIcon: IconButton(onPressed: _search, icon: const Icon(Icons.search)))),
      if (_loading) const LinearProgressIndicator(),
      if (_failed) TextButton(onPressed: _search, child: Text(_tr(context, 'Unable to load. Retry'))),
      Expanded(child: ListView(children: [
        for (final item in _items) ListTile(title: Text(item['title'] as String),
          trailing: const Icon(Icons.add), onTap: () => Navigator.pop(context, item)),
      ])),
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(_tr(context, 'Cancel')))]);
}

class _Composer extends StatefulWidget {
  const _Composer({required this.repository, this.post, this.shortcut, this.avatarUrl, this.initialReference, required this.authorName});
  final CommunityRepository repository;
  final Map<String, dynamic>? post, initialReference;
  final String? shortcut, avatarUrl;
  final String authorName;
  @override
  State<_Composer> createState() => _ComposerState();
}
class _ComposerState extends State<_Composer> {
  late final _body = TextEditingController(text: widget.post?['body'] as String? ?? widget.initialReference?['title'] as String? ?? '');
  late String _type = widget.post?['type'] as String? ?? (widget.shortcut == 'question' ? 'QUESTION' : 'GENERAL');
  bool _busy = false, _failed = false, _picking = false;
  final _files = <({String name, Uint8List bytes})>[];
  late Map<String, dynamic>? _reference = widget.initialReference ?? widget.post?['reference'] as Map<String, dynamic>?;
  late bool _referenceChanged = widget.initialReference != null;
  Timer? _mentionTimer;
  int _mentionVersion = 0;
  List<ChatParticipant> _mentions = [];
  String? _mentionPrefix;
  bool get _canSubmit => !_busy && !_picking && (_body.text.trim().isNotEmpty || _files.isNotEmpty);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.shortcut == 'photo') { _pick(imagesOnly: true); }
      if (widget.shortcut == 'file') { _pick(); }
      if (widget.shortcut == 'project') { _choose(); }
    });
  }
  @override
  void dispose() { _mentionTimer?.cancel(); _body.dispose(); super.dispose(); }
  void _bodyChanged(String value) {
    _mentionTimer?.cancel();
    final version = ++_mentionVersion;
    final cursor = _body.selection.baseOffset;
    final match = cursor < 0 || cursor > value.length ? null : RegExp(r'(?:^|\s)@([a-zA-Z0-9._]{1,40})$').firstMatch(value.substring(0, cursor));
    setState(() { _mentions = []; _mentionPrefix = match?.group(1); });
    final prefix = _mentionPrefix;
    if (prefix == null) return;
    _mentionTimer = Timer(const Duration(milliseconds: 300), () async {
      try {
        final people = await const ProfileIdentityRepository().search('@$prefix');
        if (mounted && version == _mentionVersion) setState(() => _mentions = people.take(5).toList());
      } catch (_) { /* Suggestions are optional. */ }
    });
  }
  void _insertMention(ChatParticipant person) {
    final cursor = _body.selection.baseOffset;
    final prefix = _mentionPrefix;
    if (prefix == null || cursor < prefix.length || cursor > _body.text.length) return;
    final start = cursor - prefix.length;
    if (_body.text.substring(start, cursor) != prefix) return;
    final value = '${person.username} ';
    _body.value = TextEditingValue(text: _body.text.replaceRange(start, cursor, value), selection: TextSelection.collapsed(offset: start + value.length));
    _bodyChanged(_body.text);
  }
  Future<void> _pick({bool imagesOnly = false}) async {
    if (_busy || _picking || _files.length >= 4) return;
    setState(() { _picking = true; _failed = false; });
    try {
      final files = await openFiles(acceptedTypeGroups: [imagesOnly ? const XTypeGroup(label: 'Images', extensions: _imageExtensions) : const XTypeGroup(label: 'Engineering files', extensions: _extensions)]);
      for (final file in files.take(4 - _files.length)) {
        if (await file.length() > 5 * 1024 * 1024) throw const FormatException('File too large');
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        setState(() => _files.add((name: file.name, bytes: bytes)));
      }
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _picking = false); }
  }
  Future<void> _choose() async {
    final item = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _ReferencePicker(repository: widget.repository));
    if (mounted && item != null) setState(() { _reference = item; _referenceChanged = true; });
  }
  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() { _busy = true; _failed = false; });
    try {
      await widget.repository.publish(_type, _body.text.trim(), id: widget.post?['id'] as String?,
        referenceKind: _referenceChanged ? (_reference?['kind'] as String? ?? 'NONE') : null,
        referenceId: _referenceChanged ? (_reference?['id'] as String?) : null, files: _files);
      if (mounted) Navigator.pop(context, true);
    } catch (_) { if (mounted) setState(() { _busy = false; _failed = true; }); }
  }
  bool _confirmingClose=false;
  bool get _dirty=>_body.text!=(widget.post?['body'] as String? ?? '')||_files.isNotEmpty||_referenceChanged||
    _type!=(widget.post?['type'] as String? ?? (widget.shortcut=='question'?'QUESTION':'GENERAL'));
  Future<void> _close() async {
    if(_busy||_picking||_confirmingClose)return;
    if(!_dirty){Navigator.pop(context);return;}
    _confirmingClose=true;
    final discard=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(_tr(ctx,'Discard changes?')),content:Text(_tr(ctx,'Your unsaved changes will be lost.')),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(_tr(ctx,'Keep editing'))),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(_tr(ctx,'Discard')))]));
    _confirmingClose=false;
    if(mounted&&discard==true)Navigator.pop(context);
  }
  @override
  Widget build(BuildContext context) => PopScope(canPop:false,onPopInvokedWithResult:(didPop,_) {
    if(!didPop){unawaited(_close());}
  },child:AlertDialog(
    title: Row(children:[
      Expanded(child:Text(_tr(context, widget.post == null ? 'Create post' : 'Edit post'))),
      IconButton(tooltip:_tr(context,'Close'),onPressed:_busy||_picking?null:_close,icon:const Icon(Icons.close)),
    ]),
    content: SizedBox(width: 600, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
        ProfileAvatar(name:widget.authorName,url:widget.avatarUrl,radius:23),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(widget.authorName,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),
          PopupMenuButton<String>(enabled:!_busy,tooltip:_tr(context,'Post type'),
            onSelected:(value)=>setState(()=>_type=value),
            itemBuilder:(ctx)=>[for(final item in _types.entries) CheckedPopupMenuItem(value:item.key,checked:item.key==_type,
              child:Text(_tr(ctx,item.value)))],
            child:Container(margin:const EdgeInsets.only(top:4),padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
              decoration:BoxDecoration(color:Theme.of(context).colorScheme.secondary.withValues(alpha:.09),borderRadius:BorderRadius.circular(8)),
              child:Row(mainAxisSize:MainAxisSize.min,children:[
                Icon(_typeIcon(_type),size:14,color:Theme.of(context).colorScheme.secondary),
                const SizedBox(width:5),
                Flexible(child:Text(_tr(context,_types[_type] ?? 'General post'),style:Theme.of(context).textTheme.labelMedium)),
                const Icon(Icons.expand_more,size:17),
              ])),
          ),
        ])),
      ]),
      const SizedBox(height:14),
      TextField(controller:_body,enabled:!_busy,autofocus:widget.shortcut==null||widget.shortcut=='question',
        maxLength:4000,minLines:4,maxLines:10,style:Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize:18),
        onChanged:_bodyChanged,decoration:InputDecoration(hintText:_tr(context,'Write your thoughts'),
          hintStyle:Theme.of(context).textTheme.bodyLarge?.copyWith(color:Theme.of(context).colorScheme.onSurfaceVariant),
          filled:false,contentPadding:const EdgeInsets.symmetric(vertical:12,horizontal:2),
          border:InputBorder.none,enabledBorder:InputBorder.none,focusedBorder:InputBorder.none,
          disabledBorder:InputBorder.none,counterText:_body.text.isEmpty?'':null)),
      for (final person in _mentions) ListTile(
        dense: true,
        leading: ProfileAvatar(name: person.name, url: person.avatarUrl, radius: 16),
        title: Text(person.name), subtitle: Text('@${person.username}'),
        onTap: _busy ? null : () => _insertMention(person),
      ),
      if (_reference != null) ListTile(
        title: Text(_reference!['title'] as String), subtitle: Text(_tr(context, _referenceKinds[_reference!['kind']] ?? 'Project')),
        trailing: IconButton(tooltip: _tr(context, 'Remove shared item'), onPressed: _busy ? null : () =>
          setState(() { _reference = null; _referenceChanged = true; }), icon: const Icon(Icons.close))),
      if(_files.any((f)=>_imageExtensions.contains(f.name.split('.').last.toLowerCase())))
        LayoutBuilder(builder:(context,constraints){
          final photos=[for(var i=0;i<_files.length;i++)if(_imageExtensions.contains(_files[i].name.split('.').last.toLowerCase()))i];
          final width=photos.length==1?constraints.maxWidth:(constraints.maxWidth-8)/2;
          return Wrap(spacing:8,runSpacing:8,children:[
            for(final i in photos) SizedBox(width:width,height:photos.length==1?200:128,child:Stack(fit:StackFit.expand,children:[
              ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.memory(_files[i].bytes,fit:BoxFit.contain,
                errorBuilder:(_,_,_)=>const Center(child:Icon(Icons.broken_image_outlined)))),
              PositionedDirectional(top:4,end:4,child:IconButton.filledTonal(tooltip:_tr(context,'Remove attachment?'),
                onPressed:_busy||_picking?null:()=>setState(()=>_files.removeAt(i)),icon:const Icon(Icons.close,size:18))),
            ])),
          ]);
        }),
      for(var i=0;i<_files.length;i++) if(!_imageExtensions.contains(_files[i].name.split('.').last.toLowerCase()))
        ListTile(dense:true,leading:const Icon(Icons.insert_drive_file_outlined),
          title:Text(_files[i].name,maxLines:1,overflow:TextOverflow.ellipsis),
          trailing:IconButton(tooltip:_tr(context,'Remove attachment?'),onPressed:_busy||_picking?null:()=>setState(()=>_files.removeAt(i)),icon:const Icon(Icons.close))),
      const Divider(height:20),
      Wrap(spacing: 6, runSpacing:4, children: [
        if (widget.post == null) TextButton.icon(onPressed: _busy || _picking || _files.length >= 4 ? null : () => _pick(imagesOnly: true),
          icon: const Icon(Icons.photo_library_outlined), label: Text(_tr(context, 'Photo'))),
        if (widget.post == null) TextButton.icon(onPressed: _busy || _picking || _files.length >= 4 ? null : () => _pick(),
          icon: const Icon(Icons.attach_file), label: Text(_tr(context, 'Add files'))),
        TextButton.icon(onPressed: _busy ? null : _choose, icon: const Icon(Icons.link), label: Text(_tr(context, 'Share an engineering item'))),
      ]),
      if (widget.post == null) Padding(padding:const EdgeInsets.only(top:4),child:Text(_tr(context,'Up to 4 files, 5 MiB each'),
        style:Theme.of(context).textTheme.bodySmall?.copyWith(color:Theme.of(context).colorScheme.onSurfaceVariant))),
      if (_failed) Text(_tr(context, 'Unable to complete this action. Please retry.')),
    ]))),
    actions: [
      SizedBox(width:double.infinity,child:FilledButton.icon(onPressed: _canSubmit ? _submit : null,
        icon:_busy?const SizedBox.square(dimension:16,child:CircularProgressIndicator(strokeWidth:2)):Icon(widget.post==null?Icons.send_outlined:Icons.check),
        label:Text(_tr(context, widget.post == null ? 'Post' : 'Save')))),
    ]));
}

class _Comments extends StatefulWidget {
  const _Comments({super.key,required this.repository, required this.postId, required this.viewer, required this.canAccept,required this.onChanged,this.focusCommentId});
  final VoidCallback onChanged;
  final CommunityRepository repository;
  final String postId;
  final String? focusCommentId;
  final String? viewer;
  final bool canAccept;
  @override
  State<_Comments> createState() => _CommentsState();
}
class _CommentsState extends State<_Comments> {
  final _body = TextEditingController();
  final _rows = <Map<String, dynamic>>[];
  bool _loading = false, _busy = false, _failed = false, _more = false;
  final _collapsed = <String>{};
  final _focus = FocusNode();
  int _page = 1, _version = 0;
  final _owner = authSession.user;
  late final SocialRefresh _live;
  final _targetKey = GlobalKey();
  bool _focusing = false, _focusMissing = false;
  bool get _current => mounted && identical(_owner,authSession.user);
  String? _replyId, _replyUsername;
  @override
  void initState() {
    super.initState();
    unawaited(_initialLoad());
    _live = SocialRefresh(canRefresh: () => _current && TickerMode.valuesOf(context).enabled &&
      !_loading && !_busy && !_focusing, refresh: _refreshVisibleComments);
  }
  @override
  void dispose() { _live.dispose(); _focus.dispose(); _body.dispose(); super.dispose(); }

  Future<void> _initialLoad() async {
    _focusing = widget.focusCommentId != null;
    await _load();
    final target = widget.focusCommentId;
    if (target == null || !_current) return;
    // A notification can refer to a comment outside the first page.
    while (_current && !_failed && !_busy && !_loading && _more && _page < 20 &&
        !_rows.any((r)=>r['id']==target)) {
      await _load(more:true);
    }
    if (!_current) return;
    setState(() { _focusing=false; _focusMissing=!_rows.any((r)=>r['id']==target); });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current) return;
      final targetContext = _targetKey.currentContext;
      if (targetContext != null) {
        unawaited(Scrollable.ensureVisible(targetContext,alignment:.25,
          duration: const Duration(milliseconds:300)));
      }
    });
  }

  Future<void> _refreshVisibleComments() async {
    final version = _version;
    // If the previously loaded discussion was complete, include new replies
    // even when they cross a page boundary.
    final pages = _page + (_more ? 0 : 1);
    final rows = <Map<String,dynamic>>[];
    var more = false, lastPage = 1;
    for (var page=1;page<=pages;page++) {
      final result = await widget.repository.comments(widget.postId,page:page);
      if (!_current || _version!=version || _busy || _loading) return;
      rows.addAll(communityItems(result));
      more = result['hasMore']==true;
      lastPage=page;
      if (!more) break;
    }
    if (!_current || _version!=version || _busy || _loading) return;
    setState(() {
      final ids=<Object?>{};
      _rows..clear()..addAll(rows.where((r)=>ids.add(r['id'])));
      _more=more; _page=lastPage;
    });
  }
  Future<void> _load({bool more = false}) async {
    if (!_current || _loading) return;
    _version++;
    setState(() { _loading = true; _failed = false; });
    try {
      final page = more ? _page + 1 : 1;
      final result = await widget.repository.comments(widget.postId, page: page);
      if (_current) {
        setState(() {
          if (!more) _rows.clear();
          final ids=_rows.map((row)=>row['id']).toSet();
          _rows.addAll(communityItems(result).where((row)=>ids.add(row['id']))); _more = result['hasMore'] == true; _page = page;
        });
      }
    } catch (_) { if (_current) setState(() => _failed = true); }
    finally { if (_current) setState(() => _loading = false); }
  }
  Future<void> _mutate({String? id}) async {
    if (!_current || _focusing || _busy || _loading || (id == null && _body.text.trim().isEmpty)) return;
    setState(() { _version++; _busy = true; _failed = false; });
    final onChanged = widget.onChanged;
    try {
      if (id == null) {
        await widget.repository.comment(widget.postId, _body.text.trim(), parentId: _replyId);
        soundService.play(EngiSound.send);
        _collapsed.remove(_replyId);
        if (_current) { _body.clear(); setState(() { _replyId = null; _replyUsername = null; }); }
      }
      else { await widget.repository.deleteComment(id); }
      onChanged();
      if (_current) { await _load(); }
    } catch (_) { if (_current) setState(() => _failed = true); }
    finally { if (_current) setState(() => _busy = false); }
  }
  Future<void> _accept(Map<String, dynamic> row) async {
    if (!_current || _focusing || _busy || _loading) return;
    setState(() { _version++; _busy = true; _failed = false; });
    final onChanged = widget.onChanged;
    try {
      await widget.repository.answer(widget.postId, row['id'] as String, row['accepted'] != true);
      onChanged();
      if (_current) { await _load(); }
    } catch (_) { if (_current) setState(() => _failed = true); }
    finally { if (_current) setState(() => _busy = false); }
  }

  List<({Map<String,dynamic> row, int depth})> _thread() {
    final ids = _rows.map((r) => r['id']).toSet();
    final children = <Object?,List<Map<String,dynamic>>>{};
    for (final row in _rows) {
      final parent = row['parentId'];
      children.putIfAbsent(ids.contains(parent) ? parent : null, () => []).add(row);
    }
    final result = <({Map<String,dynamic> row,int depth})>[];
    final seen = <Object?>{};
    void visit(Map<String,dynamic> row,int depth) {
      if (!seen.add(row['id'])) return;
      result.add((row:row,depth:depth));
      if (_collapsed.contains(row['id'])) { return; }
      for (final child in children[row['id']] ?? const <Map<String,dynamic>>[]) {
        visit(child,depth < 3 ? depth+1 : 3);
      }
    }
    for (final root in children[null] ?? const <Map<String,dynamic>>[]) { visit(root,0); }

    return result;
  }

  Widget _commentCard(Map<String,dynamic> row,int depth) {
    final theme = Theme.of(context);
    final author = ChatParticipant.fromJson(Map<String,dynamic>.from(row['author'] as Map));
    final accepted = row['accepted'] == true;
    final created = DateTime.tryParse(row['createdAt'] as String? ?? '')?.toLocal();
    final replies = _rows.where((r) => r['parentId'] == row['id']).length;
    final isReply = row['parentId'] != null;
    final indent=MediaQuery.sizeOf(context).width<480 ? 10.0 : 22.0;
    return Padding(key:row['id']==widget.focusCommentId ? _targetKey : ValueKey(row['id']),padding: EdgeInsetsDirectional.only(start: depth*indent,bottom: 8),child: DecoratedBox(
      decoration: BoxDecoration(border: isReply ? BorderDirectional(start: BorderSide(color:theme.colorScheme.outlineVariant,width:2)) : null),
      child: Padding(padding: EdgeInsetsDirectional.only(start:isReply?10:0), child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,children: [
        ProfileAvatar(name:author.name,url:author.avatarUrl,radius:isReply?15:18),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
          Container(width: double.infinity,padding: const EdgeInsets.symmetric(horizontal:12,vertical:9),
            decoration: BoxDecoration(color: Color.alphaBlend(theme.colorScheme.onSurface.withValues(alpha:.045),theme.colorScheme.surface),
              borderRadius: BorderRadius.circular(14),border: accepted || row['id']==widget.focusCommentId ? Border.all(color:theme.colorScheme.secondary) : null),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
              Wrap(spacing:8,runSpacing:2,crossAxisAlignment:WrapCrossAlignment.center,children: [
                Text(author.name,style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                if (created != null) Text('· ${notificationAge(created,DateTime.now(),arabic:context.isArabic)}',style: theme.textTheme.labelSmall?.copyWith(color:theme.colorScheme.onSurfaceVariant)),
              ]),
              if (isReply) Text('${_tr(context,'Replying to')} ${row['parentUsername'] == null ? _tr(context,'Original comment unavailable') : '@${row['parentUsername']}'}',style: theme.textTheme.labelSmall?.copyWith(color:theme.colorScheme.secondary)),
              if (accepted) Padding(padding: const EdgeInsets.symmetric(vertical: 5),child: _CommunityTag(icon: Icons.check_circle_outline,label: _tr(context,'Best answer'))),
              const SizedBox(height: 5),
              SelectableText(row['body'] as String),
            ])),
          Wrap(spacing: 4,children: [
            _CommunityAction(icon: row['liked']==true?Icons.favorite:Icons.favorite_border,label: (row['likeCount'] as int? ?? 0)>0 ? '${_tr(context,'Like')} ${row['likeCount']}' : _tr(context,'Like'),
              selected:row['liked']==true,onTap:_busy?null:() => _like(row)),
            _CommunityAction(icon: Icons.reply,label: _tr(context,'Reply'),onTap: _busy ? null : () {
              setState(() { _replyId = row['id'] as String; _replyUsername = author.username; });
              _focus.requestFocus();
            }),
            if (replies>0) TextButton(onPressed:() => setState(() {
              final id = row['id'] as String;
              if (!_collapsed.add(id)) { _collapsed.remove(id); }
            }),child:Text('${_tr(context,_collapsed.contains(row['id'])?'View replies':'Hide replies')} ($replies)')),
            if (widget.canAccept && row['parentId'] == null)
              _CommunityAction(icon: Icons.check_circle_outline,label: _tr(context,accepted ? 'Remove best answer' : 'Mark best answer'),
                selected: accepted,onTap: _busy || _loading ? null : () => _accept(row)),
          ]),
        ])),
        PopupMenuButton<String>(enabled:!_busy,onSelected:(_) {
            if (author.id == widget.viewer) { _mutate(id:row['id'] as String); }
            else { _reportContent(context,widget.repository,'comments',row['id'] as String); }
          },itemBuilder:(ctx)=>[PopupMenuItem(value:'action',child:Text(_tr(ctx,author.id==widget.viewer?'Delete':'Report comment')))]),
      ]))));
  }

  Future<void> _like(Map<String,dynamic> row) async {
    if (!_current || _focusing || _busy || _loading) return;
    final active = row['liked'] != true;
    setState(() { _version++; _busy = true; });
    try {
      await widget.repository.likeComment(row['id'] as String,active);
      if (active) { soundService.play(EngiSound.interaction); }
      if (_current) { setState(() { row['liked']=active; row['likeCount']=((row['likeCount'] as int? ?? 0)+(active?1:-1)).clamp(0,2147483647); }); }
    } catch (_) { if (_current) { setState(() => _failed=true); } }
    finally { if (_current) { setState(() => _busy=false); } }
  }
  @override
  Widget build(BuildContext context) {
    final thread = _thread();
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      if (_loading || _focusing) const LinearProgressIndicator(minHeight:2),
      if (_focusMissing) Text(context.isArabic ? 'التعليق غير متاح أو خارج الصفحات المحمّلة.' : 'The comment is unavailable or outside the loaded pages.'),
      if (_failed) TextButton(onPressed:() => _load(),child:Text(_tr(context,'Unable to load. Retry'))),
      for (final item in thread) _commentCard(item.row,item.depth),
      if (_more) TextButton(onPressed:_loading?null:() => _load(more:true),child:Text(_tr(context,'Load more'))),
      if (!_loading && thread.isEmpty) Padding(padding:const EdgeInsets.all(12),child:Text(_tr(context,'No comments yet'))),
      if (_replyId != null) Row(children:[
        Expanded(child:Text('${_tr(context,'Replying to')} @$_replyUsername')),
        IconButton(onPressed:_busy?null:() => setState(() { _replyId=null; _replyUsername=null; }),icon:const Icon(Icons.close)),
      ]),
      Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Expanded(child:TextField(focusNode:_focus,controller:_body,enabled:!_busy,maxLength:2000,maxLines:3,minLines:1,
          onChanged:(_) => setState(() {}),decoration:InputDecoration(counterText:'',hintText:_tr(context,'Write a comment…')))),
        const SizedBox(width:8),
        IconButton.filled(tooltip:_tr(context,'Send'),onPressed:_busy||_loading||_body.text.trim().isEmpty?null:() => _mutate(),icon:const Icon(Icons.send_outlined)),
      ]),
    ]);
  }

}

Future<void> _reportContent(BuildContext context, CommunityRepository repository, String kind, String id) async {
  final sent = await showDialog<bool>(context: context, builder: (_) => _ReportContent(repository: repository, kind: kind, id: id));
  if (context.mounted && sent == true) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context, 'Report sent'))));
  }
}

class _ReportContent extends StatefulWidget {
  const _ReportContent({required this.repository, required this.kind, required this.id});
  final CommunityRepository repository;
  final String kind, id;
  @override
  State<_ReportContent> createState() => _ReportContentState();
}
class _ReportContentState extends State<_ReportContent> {
  final _detail = TextEditingController();
  String _reason = 'SPAM';
  bool _busy = false, _failed = false;
  @override
  void dispose() { _detail.dispose(); super.dispose(); }
  Future<void> _send() async {
    if (_busy) return;
    setState(() { _busy = true; _failed = false; });
    try {
      await widget.repository.report(widget.kind, widget.id, _reason, _detail.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (_) { if (mounted) setState(() { _busy = false; _failed = true; }); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context, widget.kind == 'posts' ? 'Report post' : 'Report comment')),
    content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
      DropdownButtonFormField<String>(initialValue: _reason, isExpanded: true,
        decoration: InputDecoration(labelText: _tr(context, 'Reason')),
        items: const {'SPAM':'Spam','HARASSMENT':'Harassment','FRAUD':'Fraud','OTHER':'Other'}.entries.map((e) =>
          DropdownMenuItem(value: e.key, child: Text(_tr(context,e.value)))).toList(),
        onChanged: _busy ? null : (value) => setState(() => _reason = value ?? 'SPAM')),
      const SizedBox(height: 12),
      TextField(controller: _detail, enabled: !_busy, maxLength: 500, maxLines: 3,
        decoration: InputDecoration(labelText: _tr(context, 'Additional details'))),
      if (_failed) Text(_tr(context, 'Unable to complete this action. Please retry.')),
    ])),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(_tr(context,'Cancel'))),
      FilledButton(onPressed: _busy ? null : _send, child: Text(_tr(context,'Report'))),
    ]);
}

Future<void> openCommunityBlockedMembers(BuildContext context) => showDialog<void>(context:context,builder:(_) => _BlockedMembers(repository:CommunityRepository()));

class _BlockedMembers extends StatefulWidget {
  const _BlockedMembers({required this.repository});
  final CommunityRepository repository;
  @override
  State<_BlockedMembers> createState() => _BlockedMembersState();
}
class _BlockedMembersState extends State<_BlockedMembers> {
  final _people = <ChatParticipant>[];
  int _page = 0;
  bool _loading = false, _more = false, _failed = false, _busy = false;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() { _loading = true; _failed = false; if (reset) { _page = 0; _people.clear(); } });
    try {
      final result = await widget.repository.blocked(page: _page + 1);
      if (!mounted) return;
      setState(() {
        _people.addAll(communityItems(result).map(ChatParticipant.fromJson));
        _page++; _more = result['hasMore'] == true;
      });
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  Future<void> _unblock(String id) async {
    if (_busy || _loading) return;
    setState(() => _busy = true);
    try {
      await widget.repository.block(id, false);
      if (mounted) await _load(reset: true);
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context,'Blocked members')),
    content: SizedBox(width: 440, height: 340, child: Column(children: [
      if (_loading) const LinearProgressIndicator(),
      if (_failed) TextButton(onPressed: () => _load(reset: true), child: Text(_tr(context,'Unable to load. Retry'))),
      Expanded(child: ListView(children: [
        if (!_loading && !_failed && _people.isEmpty) Text(_tr(context,'No blocked members')),
        for (final person in _people) ListTile(
          leading: ProfileAvatar(name: person.name,url: person.avatarUrl,radius: 18),
          title: Text(person.name), subtitle: Text('@${person.username}'),
          trailing: TextButton(onPressed: _busy || _loading ? null : () => _unblock(person.id), child: Text(_tr(context,'Unblock')))),
        if (_more && !_failed) TextButton(onPressed: _loading || _busy ? null : () => _load(), child: Text(_tr(context,'Load more'))),
      ])),
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(context),child: Text(_tr(context,'Close')))]);
}

class _CommunitySurface extends StatelessWidget {
  const _CommunitySurface({required this.child, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero, elevation: 2,
    shadowColor: Theme.of(context).colorScheme.shadow.withValues(alpha:.24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(padding: padding, child: child));
}

class _CommunityIcon extends StatelessWidget {
  const _CommunityIcon({required this.icon});
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(width: 44, height: 44, decoration: BoxDecoration(
      color: colors.secondary.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: colors.secondary, size: 22));
  }
}

class _CommunityTag extends StatelessWidget {
  const _CommunityTag({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: colors.secondary.withValues(alpha: .10), borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: colors.secondary), const SizedBox(width: 5),
        Flexible(child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: colors.secondary, fontWeight: FontWeight.w700))),
      ]));
  }
}

IconData _typeIcon(String? type) => switch (type) {
  'QUESTION' => Icons.help_outline, 'DISCUSSION' => Icons.forum_outlined,
  'PROJECT_UPDATE' => Icons.account_tree_outlined, 'EDUCATIONAL' => Icons.school_outlined,
  'OPPORTUNITY' => Icons.work_outline, 'TEAMMATES' => Icons.group_outlined, _ => Icons.article_outlined,
};

class _CommunityAction extends StatefulWidget {
  const _CommunityAction({required this.label, required this.icon, required this.onTap, this.selected = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool selected;
  @override
  State<_CommunityAction> createState() => _CommunityActionState();
}
class _CommunityActionState extends State<_CommunityAction> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = _hover && widget.onTap != null;
    return MouseRegion(onEnter: (_) => setState(() => _hover = true), onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(color: active ? colors.secondary.withValues(alpha: .06) : Colors.transparent,
          borderRadius: BorderRadius.circular(10)),
        child: TextButton.icon(onPressed: widget.onTap,
          style: TextButton.styleFrom(
            foregroundColor: widget.selected ? colors.secondary : colors.onSurfaceVariant,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          icon: AnimatedScale(scale: widget.selected ? 1.10 : _hover && widget.onTap != null ? 1.06 : 1, duration: const Duration(milliseconds: 160),
            child: Icon(widget.icon, size: 19)),
          label: Text(widget.label, style: TextStyle(fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500)))));
  }
}

final _communityMediaApi = AuthApi();
String? _referenceImage(Map<String,dynamic> reference) {
  final path = reference['imageUrl'];
  if (reference['kind'] == 'COMPONENT') return _communityMediaApi.resolveCatalogImage(path);
  if (reference['kind'] == 'LISTING') return _communityMediaApi.resolveListingImage(path);
  if (path is! String || !RegExp(r'^/projects/[a-f0-9-]{36}/images/[a-f0-9-]{36}$').hasMatch(path) ||
      !path.startsWith('/projects/${reference['id']}/images/')) {
    return null;
  }
  return Uri.parse(const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:3000')).resolve(path).toString();
}

class _SharedReferenceCard extends StatelessWidget {
  const _SharedReferenceCard({required this.reference, this.onTap});
  final Map<String,dynamic> reference;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kind = reference['kind'];
    final image = _referenceImage(reference);
    final icon = kind == 'PROJECT' ? Icons.account_tree_outlined : kind == 'COMPONENT' ? Icons.memory : Icons.storefront_outlined;
    final description = reference['description'] as String? ?? '';
    final detail = reference['detail'] as String? ?? '';
    final price = reference['price'];
    final category = kind == 'PROJECT' ? 'Shared project' : kind == 'COMPONENT' ? 'Shared component' : 'Shared listing';
    return Material(color: Color.alphaBlend(theme.colorScheme.onSurface.withValues(alpha:.055),theme.colorScheme.surface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),side:BorderSide(color:theme.colorScheme.outline.withValues(alpha:.20))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 104, height: 104, child: ClipRRect(borderRadius: BorderRadius.circular(10),
          child: image == null ? Center(child: _CommunityIcon(icon: icon)) :
            Image.network(image, fit: BoxFit.cover, errorBuilder: (_, _, _) => Center(child: _CommunityIcon(icon: icon))))),
        const SizedBox(width: 13),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_tr(context, category), style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(reference['title'] as String, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
          if (description.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5),child: Text(description, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall)),
          if (detail.isNotEmpty || price != null) Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 8, runSpacing: 4, children: [
            if (price != null) Text('₪ $price', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.secondary)),
            if (detail.isNotEmpty) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
          ])),
          if (onTap != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_tr(context,'View details'), style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.secondary))),
        ])),
        if (onTap != null) const Icon(Icons.chevron_right),
      ]))));
  }
}

String _attachmentName(Map<String,dynamic> file) {
  final raw = file['filename'] as String? ?? '';
  final name = communityAttachmentName(raw, file['mime'] as String? ?? '');
  return name;
}

class _CommunityGallery extends StatefulWidget {
  const _CommunityGallery({super.key, required this.repository, required this.postId, required this.files});
  final CommunityRepository repository;
  final String postId;
  final List<Map<String,dynamic>> files;
  @override
  State<_CommunityGallery> createState() => _CommunityGalleryState();
}
class _CommunityGalleryState extends State<_CommunityGallery> {
  final _cache = <String,Future<Uint8List>>{};
  Future<Uint8List> _bytes(Map<String,dynamic> file) => _cache.putIfAbsent(file['id'] as String,
    () => widget.repository.attachment(widget.postId,file['id'] as String));
  @override
  void didUpdateWidget(covariant _CommunityGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = widget.files.map((f) => f['id']).toSet();
    _cache.removeWhere((id,_) => !ids.contains(id));
  }
  Widget _tile(int index, bool single) {
    final file = widget.files[index];
    return ClipRRect(borderRadius: BorderRadius.circular(12), child: ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .35),
      child: FutureBuilder<Uint8List>(future: _bytes(file), builder: (ctx,snapshot) {
        if (snapshot.hasError) {
          return Center(child: TextButton(onPressed: () {
            setState(() => _cache.remove(file['id']));
          },child: Text(_tr(ctx,'Unable to load. Retry'))));
        }
        final data = snapshot.data;
        if (data == null) return const SizedBox(height: 150,child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
        return InkWell(onTap: () => showDialog<void>(context: context, builder: (_) =>
          _GalleryViewer(files: widget.files, initial: index, load: _bytes)),
          child: Image.memory(data, fit: single ? BoxFit.contain : BoxFit.cover,
            width: double.infinity, height: single ? null : double.infinity, errorBuilder: (_,_,_) => const Icon(Icons.broken_image_outlined)));
      })));
  }
  @override
  Widget build(BuildContext context) {
    final count = widget.files.length;
    if (count == 0) return const SizedBox.shrink();
    if (count == 1) return ConstrainedBox(constraints: BoxConstraints(maxHeight: (MediaQuery.sizeOf(context).height*.65).clamp(160.0,520.0).toDouble()),child: _tile(0,true));
    return Column(children: [
      for (var row = 0; row < (count + 1) ~/ 2; row++) Padding(padding: EdgeInsets.only(top: row == 0 ? 0 : 6),
        child: SizedBox(height: 185,child: Row(children: [
          Expanded(child: _tile(row * 2,false)),
          if (row * 2 + 1 < count) ...[const SizedBox(width: 6), Expanded(child: _tile(row * 2 + 1,false))],
        ]))),
    ]);
  }
}

class _GalleryViewer extends StatefulWidget {
  const _GalleryViewer({required this.files, required this.initial, required this.load});
  final List<Map<String,dynamic>> files;
  final int initial;
  final Future<Uint8List> Function(Map<String,dynamic>) load;
  @override
  State<_GalleryViewer> createState() => _GalleryViewerState();
}
class _GalleryViewerState extends State<_GalleryViewer> {
  late int _index = widget.initial;
  late final _controller = PageController(initialPage: widget.initial);
  bool _busy = false;
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  Future<void> _download() async {
    if (_busy) return;
    final file = widget.files[_index];
    setState(() => _busy = true);
    try {
      final bytes = await widget.load(file);
      if (!mounted) return;
      await saveCommunityFile(bytes,_attachmentName(file),file['mime'] as String);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context,'Unable to complete this action. Please retry.'))));
      }
    } finally { if (mounted) setState(() => _busy = false); }
  }
  void _move(int delta) => _controller.animateToPage(_index + delta, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  @override
  Widget build(BuildContext context) => Dialog(child: SizedBox(width: 980,height: MediaQuery.sizeOf(context).height * .80,
    child: Column(children: [
      Padding(padding: const EdgeInsets.all(8), child: Row(children: [
        const SizedBox(width: 8),
        Expanded(child: Text('${_index + 1} / ${widget.files.length} · ${_tr(context,'Photos')}',style: Theme.of(context).textTheme.titleMedium)),
        IconButton(tooltip: _tr(context,'Download'), onPressed: _busy ? null : _download,icon: const Icon(Icons.download_outlined)),
        IconButton(tooltip: _tr(context,'Close'), onPressed: () => Navigator.pop(context),icon: const Icon(Icons.close)),
      ])),
      Expanded(child: PageView.builder(controller: _controller, itemCount: widget.files.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_,i) => FutureBuilder<Uint8List>(future: widget.load(widget.files[i]),builder: (ctx,snapshot) {
          if (snapshot.hasError) return Center(child: Text(_tr(ctx,'Unable to load. Retry')));
          final bytes = snapshot.data;
          if (bytes == null) return const Center(child: CircularProgressIndicator());
          return InteractiveViewer(child: Center(child: Image.memory(bytes,fit: BoxFit.contain)));
        }))),
      Row(mainAxisAlignment: MainAxisAlignment.center,children: [
        IconButton(tooltip: _tr(context,'Previous image'),onPressed: _index > 0 ? () => _move(-1) : null,icon: const Icon(Icons.chevron_left)),
        for (var i = 0; i < widget.files.length; i++) Padding(padding: const EdgeInsets.all(4),child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),height: 7,width: _index == i ? 20 : 7,
          decoration: BoxDecoration(color: _index == i ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.outlineVariant,borderRadius: BorderRadius.circular(6)))),
        IconButton(tooltip: _tr(context,'Next image'),onPressed: _index + 1 < widget.files.length ? () => _move(1) : null,icon: const Icon(Icons.chevron_right)),
      ]),
      const SizedBox(height: 8),
    ])));
}
