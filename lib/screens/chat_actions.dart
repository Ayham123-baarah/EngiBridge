import 'package:flutter/material.dart';

import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/messaging_repository.dart';

String? _listingImage(SharedListing listing) {
  final api = AuthApi();
  try { return api.resolveListingImage(listing.imagePath); } finally { api.close(); }
}

class SharedListingThumbnail extends StatelessWidget {
  const SharedListingThumbnail({super.key, required this.listing, this.size = 48});
  final SharedListing listing;
  final double size;
  @override
  Widget build(BuildContext context) {
    final url = _listingImage(listing);
    final placeholder = Center(child: Icon(Icons.memory, color: Theme.of(context).colorScheme.secondary));
    return SizedBox(width: size, height: size, child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(color: Theme.of(context).colorScheme.surface,
        child: url == null ? placeholder : Image.network(url, fit: BoxFit.contain,
          errorBuilder: (_, _, _) => placeholder)),
    ));
  }
}

class SharedListingCard extends StatelessWidget {
  const SharedListingCard({super.key, required this.listing, this.onTap});
  final SharedListing listing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(width: 270, child: Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Center(child: SharedListingThumbnail(listing: listing, size: 108)),
          const SizedBox(height: 10),
          Text(listing.title, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('₪${listing.priceIls}', style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.secondary, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Divider(height: 1),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text('View listing', style: TextStyle(color: theme.colorScheme.secondary,
              fontWeight: FontWeight.w600))),
            Icon(Icons.arrow_forward, size: 17, color: theme.colorScheme.secondary),
          ]),
        ]),
      )),
    ));
  }
}

class ShareListingDialog extends StatefulWidget {
  const ShareListingDialog({super.key, required this.repository});
  final MessagingRepository repository;
  @override
  State<ShareListingDialog> createState() => _ShareListingDialogState();
}

class _ShareListingDialogState extends State<ShareListingDialog> {
  final _query = TextEditingController();
  List<SharedListing> _items = [];
  bool _loading = true;
  String? _error;
  int _version = 0;

  @override
  void initState() { super.initState(); _search(); }

  @override
  void dispose() { _query.dispose(); super.dispose(); }

  Future<void> _search() async {
    final version = ++_version;
    setState(() { _loading = true; _error = null; _items = []; });
    try {
      final rows = await widget.repository.shareableListings(_query.text);
      if (mounted && version == _version) setState(() => _items = rows);
    } catch (_) {
      if (mounted && version == _version) setState(() => _error = 'Could not load listings. Try again.');
    } finally {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Share a marketplace listing'),
    content: SizedBox(width: 440, height: 310, child: Column(children: [
      TextField(controller: _query, maxLength: 80, onSubmitted: (_) => _search(),
        decoration: InputDecoration(hintText: 'Search by title', counterText: '',
          suffixIcon: IconButton(tooltip: 'Find listings', onPressed: _search, icon: const Icon(Icons.search)))),
      const SizedBox(height: 8),
      if (_loading) const LinearProgressIndicator(),
      Expanded(child: _items.isEmpty
        ? Center(child: Text(_error ?? (_loading ? 'Loading…' : 'No available listings.')))
        : ListView.builder(itemCount: _items.length, itemBuilder: (_, i) {
          final item = _items[i];
          return ListTile(leading: SharedListingThumbnail(listing: item),
            title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text('₪${item.priceIls}'), trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, item));
        })),
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
  );
}

class ReportMemberDialog extends StatefulWidget {
  const ReportMemberDialog({super.key});
  @override
  State<ReportMemberDialog> createState() => _ReportMemberDialogState();
}

class _ReportMemberDialogState extends State<ReportMemberDialog> {
  String _reason = 'SPAM';
  final _detail = TextEditingController();
  @override
  void dispose() { _detail.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Report member'),
    content: SizedBox(width: 400, child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Your selected reason and written explanation will be sent to moderators. Your chat history is not attached.'),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(initialValue: _reason,
        decoration: const InputDecoration(labelText: 'Reason'),
        items: const [
          DropdownMenuItem(value: 'SPAM', child: Text('Spam')),
          DropdownMenuItem(value: 'HARASSMENT', child: Text('Harassment')),
          DropdownMenuItem(value: 'FRAUD', child: Text('Fraud')),
          DropdownMenuItem(value: 'OTHER', child: Text('Other')),
        ], onChanged: (value) { if (value != null) setState(() => _reason = value); }),
      const SizedBox(height: 12),
      TextField(controller: _detail, maxLength: 500, maxLines: 3,
        decoration: const InputDecoration(hintText: 'Optional explanation')),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(context, (reason: _reason, detail: _detail.text.trim())),
        child: const Text('Submit report')),
    ],
  );
}
