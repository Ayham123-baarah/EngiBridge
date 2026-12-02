import 'package:flutter/material.dart';

import '../design_system/widgets/profile_identity_header.dart';
import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/messaging_repository.dart';

class RecipientSearchDialog extends StatefulWidget {
  const RecipientSearchDialog({super.key, required this.repository});
  final MessagingRepository repository;

  @override
  State<RecipientSearchDialog> createState() => _RecipientSearchDialogState();
}

class _RecipientSearchDialogState extends State<RecipientSearchDialog> {
  final _query = TextEditingController();
  List<ChatParticipant> _results = [];
  bool _loading = false, _searched = false;
  String? _error;
  int _version = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (_loading || query.length < 2 || query.length > 80) return;
    final version = ++_version;
    setState(() { _loading = true; _searched = true; _error = null; _results = []; });
    try {
      final results = await widget.repository.searchRecipients(query);
      if (!mounted || version != _version) return;
      setState(() => _results = results);
    } catch (error) {
      if (!mounted || version != _version) return;
      setState(() => _error = error is AuthApiException ? error.message : 'Search unavailable. Try again.');
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New Message'),
    content: SizedBox(width: 420, height: 320, child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('recipient-query'),
          controller: _query, autofocus: true, maxLength: 80,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          onChanged: (_) => setState(() {
            _version++;
            _results = []; _loading = false; _searched = false; _error = null;
          }),
          decoration: InputDecoration(hintText: 'Search by name', counterText: '',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(tooltip: 'Search members',
              onPressed: _loading || _query.text.trim().length < 2 ? null : _search,
              icon: const Icon(Icons.arrow_forward))),
        ),
        const SizedBox(height: 12),
        if (_loading) const LinearProgressIndicator(),
        Expanded(child: _results.isEmpty
          ? Center(child: Text(_error ?? (_loading ? 'Searching…' :
            _searched ? 'No matching members.' : 'Enter at least two characters to find a member.'),
            textAlign: TextAlign.center))
          : ListView.builder(itemCount: _results.length, itemBuilder: (context, index) {
            final member = _results[index];
            return ListTile(
              leading: ProfileAvatar(name: member.name, url: member.avatarUrl, radius: 20),
              title: Text(member.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, member),
            );
          })),
      ],
    )),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
  );
}
