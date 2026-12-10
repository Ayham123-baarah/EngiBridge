import 'dart:async';

import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/messaging_repository.dart';

class RecipientSearchDialog extends StatefulWidget {
  const RecipientSearchDialog({super.key, required MessagingRepository this.repository})
    : profileSearch = null, initialQuery = '';

  const RecipientSearchDialog.profiles({super.key,
    required Future<List<ChatParticipant>> Function(String) search, this.initialQuery = ''})
    : repository = null, profileSearch = search;

  final String initialQuery;
  final MessagingRepository? repository;
  final Future<List<ChatParticipant>> Function(String)? profileSearch;

  @override
  State<RecipientSearchDialog> createState() => _RecipientSearchDialogState();
}

class _RecipientSearchDialogState extends State<RecipientSearchDialog> {
  late final _query = TextEditingController(text: widget.initialQuery);
  List<ChatParticipant> _results = [];
  bool _loading = false, _searched = false;
  String? _error;
  int _version = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery.trim().isNotEmpty) {
      _debounce = Timer(Duration.zero, _search);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    setState(() {
      _version++;
      _results = [];
      _loading = false;
      _searched = false;
      _error = null;
    });
    if (value.trim().isNotEmpty && value.trim().length <= 80) {
      _debounce = Timer(const Duration(milliseconds: 350), _search);
    }
  }

  Future<void> _search() async {
    _debounce?.cancel();
    final query = _query.text.trim();
    if (_loading || query.isEmpty || query.length > 80) return;
    final version = ++_version;
    setState(() {
      _loading = true;
      _searched = true;
      _error = null;
      _results = [];
    });
    try {
      final results = await (widget.profileSearch?.call(query) ??
          widget.repository!.searchRecipients(query));
      if (!mounted || version != _version) return;
      setState(() => _results = results);
    } catch (error) {
      if (!mounted || version != _version) return;
      setState(() => _error = error is AuthApiException
          ? error.message : 'Search unavailable. Try again.');
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final valid = _query.text.trim().isNotEmpty;
    final browsingProfiles = widget.profileSearch != null;
    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg)),
      title: Row(children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: scheme.secondary.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(browsingProfiles ? Icons.person_search_outlined : Icons.edit_square,
            color: scheme.secondary, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(browsingProfiles ? 'Find people' : 'New Message', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
        IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close)),
      ]),
      content: SizedBox(width: 420, child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(browsingProfiles
              ? 'Search by name or @username to view a member’s public profile.'
              : 'Find a member by name or username and start a conversation.',
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('recipient-query'),
            controller: _query, autofocus: true, maxLength: 80,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            onChanged: _changed,
            decoration: InputDecoration(hintText: 'Search name or @username...', counterText: '',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(EngiRadius.md)),
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_query.text.isNotEmpty)
                  IconButton(tooltip: 'Clear member search', onPressed: () {
                    _query.clear();
                    _changed('');
                  }, icon: const Icon(Icons.close, size: 18)),
                IconButton(tooltip: 'Search members',
                  onPressed: _loading || !valid ? null : _search,
                  icon: const Icon(Icons.arrow_forward)),
              ])),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: (MediaQuery.sizeOf(context).height * .32).clamp(120.0, 300.0).toDouble(),
            child: _results.isEmpty
              ? Center(child: Column(
                  mainAxisSize: MainAxisSize.min, children: [
                    if (_loading) ...[
                      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(height: 10),
                    ] else ...[
                      Icon(_error != null ? Icons.error_outline : Icons.person_search_outlined,
                        size: 26, color: scheme.onSurfaceVariant),
                      const SizedBox(height: 8),
                    ],
                    Text(_error ?? (_loading ? 'Searching…' :
                      _searched ? 'No matching members.' : valid ? 'Finding members…' : 'Type a name or username to find members.'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ))
              : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('MEMBERS', style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.2, fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Expanded(
                    child: ListView.builder(primary: false, padding: EdgeInsets.zero,
                      itemCount: _results.length, itemBuilder: (context, index) {
                        final member = _results[index];
                        return Material(color: Colors.transparent, child: ListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.md)),
                          hoverColor: scheme.secondary.withValues(alpha: .10),
                          minTileHeight: 66,
                          leading: ProfileAvatar(name: member.name, url: member.avatarUrl, radius: 20),
                          title: Text(member.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                          subtitle: member.username.isEmpty ? null : Text('@${member.username}',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: Icon(Icons.chevron_right, color: scheme.secondary),
                          onTap: () => Navigator.pop(context, member),
                        ));
                      })),
                ]),
          ),
        ],
      )),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
    );
  }
}
