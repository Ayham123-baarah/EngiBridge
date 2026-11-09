import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/marketplace_listing.dart';
import '../services/marketplace_repository.dart';

/// First Marketplace feature: submit a pending listing and view your own.
class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  late final MarketplaceRepository _repository;
  late Future<List<MarketplaceListing>> _myListings;

  @override
  void initState() {
    super.initState();
    _repository = MarketplaceRepository(Supabase.instance.client);
    _reload();
  }

  void _reload() {
    _myListings = _repository.getMyListings();
  }

  Future<void> _create() async {
    final result = await showDialog<MarketplaceListing>(
      context: context,
      builder: (context) => _CreateListingDialog(repository: _repository),
    );
    if (!mounted || result == null) return;
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Listing submitted for admin review.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Sell / My listings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 16,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sell an item', style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 6),
                      Text(
                        'Share an item with the engineering community. '
                        'Your listing goes live after approval.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                  FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add),
                    label: const Text('Create listing'),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text('My listings', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              FutureBuilder<List<MarketplaceListing>>(
                future: _myListings,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(30),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Could not load your listings.',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () => setState(_reload),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final listings = snapshot.data ?? [];
                  if (listings.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 32,
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 48,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No listings yet',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Items you submit will appear here, '
                              'along with their approval status.',
                              style: theme.textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: _create,
                              icon: const Icon(Icons.add),
                              label: const Text('Add your first item'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final listing in listings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Card(
                            margin: EdgeInsets.zero,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              title: Text(
                                listing.title,
                                style: theme.textTheme.titleMedium,
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '₪${listing.priceIls.toStringAsFixed(2)} per item'
                                      ' · Qty ${listing.quantityAvailable}',
                                    ),
                                    if (listing.status == 'rejected' &&
                                        listing.rejectionReason != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        'Rejection reason: ${listing.rejectionReason}',
                                        style: TextStyle(
                                          color: theme.colorScheme.error,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              trailing: Text(listing.status.toUpperCase()),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateListingDialog extends StatefulWidget {
  const _CreateListingDialog({required this.repository});
  final MarketplaceRepository repository;

  @override
  State<_CreateListingDialog> createState() => _CreateListingDialogState();
}

class _CreateListingDialogState extends State<_CreateListingDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  String _condition = 'used';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final listing = await widget.repository.createListing(
        title: _title.text,
        description: _description.text,
        priceIls: _price.text,
        quantityAvailable: int.parse(_quantity.text.trim()),
        itemCondition: _condition,
      );
      if (!mounted) return;
      Navigator.of(context).pop(listing);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on PostgrestException {
      if (mounted) {
        setState(() => _error = 'Could not submit the listing. Please check the details and retry.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not submit the listing. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create Marketplace listing'),
      content: SizedBox(
        width: 430,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _title,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (v) {
                    final n = (v ?? '').trim().runes.length;
                    return n < 5 || n > 120 ? 'Use 5–120 characters' : null;
                  },
                ),
                TextFormField(
                  controller: _description,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 5000,
                  decoration: const InputDecoration(labelText: 'Description'),
                  validator: (v) {
                    final n = (v ?? '').trim().runes.length;
                    return n < 10 || n > 5000 ? 'Use 10–5000 characters' : null;
                  },
                ),
                TextFormField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price in shekels (₪)'),
                  validator: (v) {
                    final input = (v ?? '').trim();
                    final number = num.tryParse(input);
                    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input) ||
                        number == null || number <= 0 || number > 9999999999.99) {
                      return 'Enter a positive shekel amount (up to 2 decimals)';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _quantity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Available quantity'),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    return n == null || n < 1 || n > 10000 ? 'Enter 1–10000' : null;
                  },
                ),
                DropdownButtonFormField<String>(
                  initialValue: _condition,
                  decoration: const InputDecoration(labelText: 'Condition'),
                  items: const [
                    DropdownMenuItem(value: 'new', child: Text('New')),
                    DropdownMenuItem(value: 'used', child: Text('Used')),
                  ],
                  onChanged: _saving ? null : (value) {
                    if (value != null) setState(() => _condition = value);
                  },
                ),
                const SizedBox(height: 12),
                const Text('Your listing will be PENDING until an admin approves it.'),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Submit'),
        ),
      ],
    );
  }
}
