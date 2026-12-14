import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';
import '../services/community_repository.dart';

class AdminCommunityReports extends StatefulWidget {
  const AdminCommunityReports({super.key});
  @override
  State<AdminCommunityReports> createState() => _AdminCommunityReportsState();
}
class _AdminCommunityReportsState extends State<AdminCommunityReports> {
  final _repo = CommunityRepository();
  List<Map<String,dynamic>> _reports = [];
  bool _loading = false, _failed = false, _busy = false;
  String _text(String en,String ar) => context.isArabic ? ar : en;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (_loading) return;
    setState(() { _loading = true; _failed = false; });
    try {
      final result = await _repo.reports();
      if (mounted) setState(() => _reports = communityItems(result));
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  Future<void> _resolve(String id, bool hide) async {
    if (_busy) return;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(hide ? _text('Hide reported content?','إخفاء المحتوى؟') : _text('Dismiss report?','رفض البلاغ؟')),
      content: Text(hide ? _text('The content will no longer be public. A project will be unpublished and require review before publication.','لن يظهر المحتوى للعموم. سيحتاج المشروع إلى مراجعة قبل إعادة نشره.') :
        _text('The content will remain visible.','سيبقى المحتوى ظاهراً.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx,false),child: Text(_text('Cancel','إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(ctx,true),child: Text(_text('Confirm','تأكيد'))),
      ]));
    if (!mounted || ok != true || _busy) return;
    setState(() => _busy = true);
    try {
      await _repo.resolveReport(id,hide ? 'HIDE' : 'DISMISS');
      if (mounted) await _load();
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch,children: [
    Text(_text('Pending content reports','بلاغات المحتوى المعلقة'),style: Theme.of(context).textTheme.titleLarge),
    const SizedBox(height: 12),
    if (_loading) const LinearProgressIndicator(),
    if (_failed) TextButton(onPressed: _load,child: Text(_text('Unable to load or update. Retry','تعذر التحميل أو التحديث. حاول مجدداً'))),
    if (!_loading && !_failed && _reports.isEmpty) Text(_text('No pending reports','لا توجد بلاغات معلقة')),
    for (final row in _reports) Builder(builder: (context) {
      final target = row['target'] as Map?;
      final author = target?['author'] as Map?;
      return Card(child: Padding(padding: const EdgeInsets.all(16),child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,children: [
          Text('${row['targetKind'] == 'PROJ_COMMENT' ? 'PROJECT COMMENT' : row['targetKind']} · ${row['reason']}',style: Theme.of(context).textTheme.titleMedium),
          Text('${_text('Reported by','المبلّغ')}: ${row['reporterName']}'),
          Text('${_text('Author','الكاتب')}: ${author?['name'] ?? '—'}'),
          if ((row['detail'] as String? ?? '').isNotEmpty) SelectableText(row['detail'] as String),
          const Divider(),
          if (target == null) Text(_text('Content no longer exists','المحتوى لم يعد موجوداً'))
          else ...[
            SelectableText(target['body'] as String? ?? ''),
            if (target['hiddenAt'] != null) Text(_text('Already hidden','مخفي بالفعل')),
            if (target['_count'] != null) Text('${(target['_count'] as Map)['attachments']} ${_text('attachments','مرفقات')}'),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 8,children: [
            OutlinedButton(onPressed: _busy || _loading ? null : () => _resolve(row['id'] as String,false),child: Text(_text('Dismiss','رفض البلاغ'))),
            FilledButton(onPressed: _busy || _loading || target == null ? null : () => _resolve(row['id'] as String,true),child: Text(_text('Hide content','إخفاء المحتوى'))),
          ]),
        ])));
    }),
  ]);
}
