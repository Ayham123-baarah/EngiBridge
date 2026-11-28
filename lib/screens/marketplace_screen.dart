import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';

import '../models/listing_photo.dart';
import '../models/listing_category.dart';
import '../design_system/widgets/private_listing_photo.dart';
import '../services/auth_session.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../models/marketplace_listing.dart';
import '../services/marketplace_repository.dart';

TextStyle? _heading(BuildContext context) =>
    Theme.of(context).textTheme.headlineSmall?.copyWith(
      fontFamily: 'EngiSerif', color: EngiColors.primary,
      fontWeight: FontWeight.w700,
    );

Widget _panel(Widget child) => Card(
  color: const Color(0xFFFFFBF3),
  margin: EdgeInsets.zero,
  child: Padding(padding: const EdgeInsets.all(20), child: child),
);

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key, this.openCreate = false,
    this.repository = const MarketplaceRepository()});

  final bool openCreate;
  final MarketplaceRepository repository;

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  Future<List<MarketplaceListing>>? _myListings;
  String _filter = 'all';
  late bool _creating;

  @override
  void initState() {
    super.initState();
    _creating = widget.openCreate;
    if (!_creating) _reload();
  }

  void _reload() {
    _myListings = widget.repository.getMyListings();
  }

  void _showListings() => setState(() {
    _creating = false;
    _filter = 'all';
    _reload();
  });

  void _submitted(MarketplaceListing listing) {
    _showListings();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Listing submitted for admin review.')),
    );
  }

  Widget _listing(MarketplaceListing listing) {
    final (label, color, icon) = switch (listing.status) {
      'pending' => ('Pending review', const Color(0xFF855613), Icons.schedule),
      'approved' => ('Published', EngiColors.accentDark, Icons.check_circle_outline),
      'rejected' => ('Rejected', const Color(0xFF9B3027), Icons.info_outline),
      _ => (listing.status, EngiColors.muted, Icons.info_outline),
    };
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(6)),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Flexible(child: Text(label,
                style: TextStyle(color: color, fontWeight: FontWeight.w600))),
            ])),
        ),
      ]),
      const SizedBox(height: 12),
      if (listing.imageUrls.isNotEmpty) ...[
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final path in listing.imageUrls)
            SizedBox(width: 92, height: 80, child: PrivateListingPhoto(path: path)),
        ]),
        const SizedBox(height: 12),
      ],
      Text(listing.title, style: Theme.of(context).textTheme.titleLarge
        ?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Wrap(spacing: 20, runSpacing: 6, children: [
        Text('${EngiProductCard.formatPrice(listing.priceIls)} per item',
          style: const TextStyle(color: EngiColors.primary, fontWeight: FontWeight.w700)),
        Text('Quantity: ${listing.quantityAvailable}'),
      ]),
      if (listing.status == 'rejected' && listing.rejectionReason != null) ...[
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 6),
        Text('Review feedback', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(listing.rejectionReason!),
      ],
    ]));
  }

  Widget _listings(BuildContext context) => FutureBuilder<List<MarketplaceListing>>(
    future: _myListings,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: Padding(padding: EdgeInsets.all(32),
          child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Could not load your listings.'),
          TextButton.icon(onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh), label: const Text('Try again')),
        ]));
      }
      final listings = snapshot.data ?? [];
      final visible = listings.where((l) => _filter == 'all' || l.status == _filter);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final entry in [('all', 'All'), ('pending', 'Pending'),
            ('approved', 'Published'), ('rejected', 'Rejected')])
            ChoiceChip(
              label: Text('${entry.$2}  ${entry.$1 == 'all' ? listings.length : listings.where((l) => l.status == entry.$1).length}'),
              selected: _filter == entry.$1,
              showCheckmark: false,
              selectedColor: EngiColors.accent,
              labelStyle: TextStyle(color: _filter == entry.$1
                ? EngiColors.accentInk : EngiColors.primary),
              onSelected: (_) => setState(() => _filter = entry.$1),
            ),
        ]),
        const SizedBox(height: 16),
        if (visible.isEmpty)
          _panel(Column(children: [
            const Icon(Icons.inventory_2_outlined, color: EngiColors.primary, size: 36),
            const SizedBox(height: 12),
            Text(listings.isEmpty ? 'No listings yet' : 'No listings in this status',
              style: Theme.of(context).textTheme.titleMedium),
            if (listings.isEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => setState(() => _creating = true),
                child: const Text('Create your first listing')),
            ],
          ]))
        else
          for (final listing in visible)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: _listing(listing)),
      ]);
    },
  );

  @override
  Widget build(BuildContext context) {
    if (_creating) {
      return CreateListingPage(
        repository: widget.repository,
        onSubmitted: _submitted,
        onCancel: () {
          if (widget.openCreate && _myListings == null) {
            Navigator.of(context).pop();
          } else {
            _showListings();
          }
        },
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('My listings'),
        backgroundColor: EngiColors.surface,
        actions: [IconButton(tooltip: 'Refresh listings',
          onPressed: () => setState(_reload), icon: const Icon(Icons.refresh))],
      ),
      body: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(padding: EdgeInsets.all(
          EngiContent.insetFor(MediaQuery.sizeOf(context).width)), children: [
          LayoutBuilder(builder: (context, area) {
            final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Your listings', style: _heading(context)),
              const SizedBox(height: 6),
              const Text('Track your submissions and their review status.'),
            ]);
            final action = FilledButton.icon(
              onPressed: () => setState(() => _creating = true),
              style: FilledButton.styleFrom(backgroundColor: EngiColors.accent,
                foregroundColor: EngiColors.accentInk),
              icon: const Icon(Icons.add), label: const Text('Create listing'));
            return area.maxWidth >= 620
              ? Row(children: [Expanded(child: copy), const SizedBox(width: 12), action])
              : Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [copy, const SizedBox(height: 12), action]);
          }),
          const SizedBox(height: 24),
          _listings(context),
        ]),
      )),
    );
  }
}

class CreateListingPage extends StatefulWidget {
  const CreateListingPage({super.key, required this.repository,
    required this.onSubmitted, required this.onCancel, this.pickFiles});

  final MarketplaceRepository repository;
  final ValueChanged<MarketplaceListing> onSubmitted;
  final VoidCallback onCancel;
  final Future<List<XFile>> Function()? pickFiles;

  @override
  State<CreateListingPage> createState() => _CreateListingPageState();
}

class _CreateListingPageState extends State<CreateListingPage> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  String _condition = 'used';
  bool _saving = false;
  bool _picking = false;
  final List<ListingPhoto> _photos = [];
  String? _error;
  String? _photoError;
  List<ListingCategory>? _categories;
  int? _categoryId;
  int? _subcategoryId;
  String? _categoryError;
  bool _loadingCategories = true;

  ListingCategory? get _selectedCategory =>
    _categories?.where((c) => c.id == _categoryId).firstOrNull;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() { _loadingCategories = true; _categoryError = null; });
    try {
      final categories = await widget.repository.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _categoryId = null;
        _subcategoryId = null;
        if (categories.isEmpty) _categoryError = 'No categories available. Contact administration.';
      });
    } catch (_) {
      if (mounted) setState(() => _categoryError = 'Could not load categories.');
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  Widget _categoryFields() {
    if (_loadingCategories) return const LinearProgressIndicator();
    if (_categoryError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_categoryError!),
          TextButton(onPressed: _loadCategories, child: const Text('Retry categories')),
        ],
      );
    }
    final subs = _selectedCategory?.subcategories ?? [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<int>(
        key: const ValueKey('listing-category'),
        initialValue: _categoryId, isExpanded: true,
        decoration: const InputDecoration(labelText: 'Category'),
        hint: const Text('Select category'),
        items: [
          for (final c in _categories ?? <ListingCategory>[])
            DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: _saving ? null : (id) => setState(() {
          _categoryId = id;
          _subcategoryId = null;
        }),
        validator: (value) => value == null ? 'Select a category' : null,
      ),
      if (subs.isNotEmpty) ...[
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(
          key: ValueKey('listing-subcategory-$_categoryId'),
          initialValue: _subcategoryId, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Subcategory'),
          hint: const Text('Select subcategory'),
          items: [
            for (final sub in subs)
              DropdownMenuItem(value: sub.id, child: Text(sub.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _saving ? null : (id) => setState(() => _subcategoryId = id),
          validator: (value) => value == null ? 'Select a subcategory' : null,
        ),
      ],
      if (_selectedCategory != null && subs.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 8),
          child: Text('No subcategories for this category.')),
    ]);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    if (_picking || _saving || _photos.length >= ListingPhoto.maxCount) return;
    setState(() { _picking = true; _photoError = null; });
    try {
      final files = await (widget.pickFiles?.call() ?? openFiles(acceptedTypeGroups: const [
        XTypeGroup(label: 'Component photos',
          extensions: ['jpg', 'jpeg', 'png', 'webp'],
          mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
          uniformTypeIdentifiers: ['public.jpeg', 'public.png', 'org.webmproject.webp']),
      ]));
      if (files.length + _photos.length > ListingPhoto.maxCount) {
        throw const FormatException('Choose no more than five photos in total.');
      }
      final picked = <ListingPhoto>[];
      for (final file in files) {
        if (await file.length() > ListingPhoto.maxBytes) {
          throw const FormatException('Each photo must be at most 5 MiB.');
        }
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty || bytes.length > ListingPhoto.maxBytes) {
          throw const FormatException('Choose a nonempty photo of at most 5 MiB.');
        }
        picked.add(ListingPhoto(name: file.name, bytes: bytes));
      }
      if (mounted) setState(() => _photos.addAll(picked));
    } on FormatException catch (e) {
      if (mounted) setState(() => _photoError = e.message);
    } catch (_) {
      if (mounted) setState(() => _photoError = 'Could not select photos.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Widget _photoPicker() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Component photos', style: _heading(context)),
      const SizedBox(height: 8),
      Text('${_photos.length}/5 · JPG, PNG or WebP · 5 MiB each'),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (var i = 0; i < _photos.length; i++)
          SizedBox(width: 118, child: Column(children: [
            SizedBox(height: 90, width: 118, child: Image.memory(_photos[i].bytes,
              fit: BoxFit.contain, errorBuilder: (_, _, _) =>
                const Center(child: Icon(Icons.broken_image_outlined)))),
            if (i == 0) const Text('Cover photo')
            else TextButton(onPressed: _saving || _picking ? null : () => setState(() {
              final selected = _photos.removeAt(i);
              _photos.insert(0, selected);
            }), child: const Text('Set as cover')),
            IconButton(tooltip: 'Remove photo ${i + 1}',
              onPressed: _saving || _picking ? null : () => setState(() => _photos.removeAt(i)),
              icon: const Icon(Icons.delete_outline)),
          ])),
      ]),
      OutlinedButton.icon(
        onPressed: _saving || _picking || _photos.length >= ListingPhoto.maxCount
          ? null : _pickPhotos,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: Text(_picking ? 'Selecting…' : 'Add photos')),
      if (_photoError != null)
        Text(_photoError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      const SizedBox(height: 12),
    ],
  );

  Future<void> _submit() async {
    if (_saving || _picking || _loadingCategories || _categoryError != null ||
        !_formKey.currentState!.validate() || _selectedCategory == null) {
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      final listing = await widget.repository.createListing(
        title: _title.text, description: _description.text, priceIls: _price.text,
        quantityAvailable: int.parse(_quantity.text.trim()), itemCondition: _condition,
        photos: List.of(_photos), categoryId: _categoryId!, subcategoryId: _subcategoryId,
      );
      if (!mounted) return;
      setState(() => _saving = false);
      widget.onSubmitted(listing);
    } on AuthApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not submit the listing. Try again.');
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Widget _form(BuildContext context) => _panel(Form(
    key: _formKey,
    onChanged: () => setState(() {}),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _photoPicker(),
      const Divider(),
      const SizedBox(height: 16),
      Text('Component information', style: _heading(context)),
      const SizedBox(height: 18),
      TextFormField(
        controller: _title, enabled: !_saving, maxLength: 120,
        decoration: const InputDecoration(labelText: 'Component name',
          hintText: 'e.g. Arduino Uno R3'),
        validator: (v) {
          final n = (v ?? '').trim().runes.length;
          return n < 5 || n > 120 ? 'Use 5–120 characters' : null;
        },
      ),
      const SizedBox(height: 12),
      _categoryFields(),
      const SizedBox(height: 16),
      TextFormField(
        controller: _description, enabled: !_saving,
        minLines: 4, maxLines: 6, maxLength: 5000,
        decoration: const InputDecoration(labelText: 'Description',
          hintText: 'Describe the component, its condition and any known issues.',
          alignLabelWithHint: true),
        validator: (v) {
          final n = (v ?? '').trim().runes.length;
          return n < 10 || n > 5000 ? 'Use 10–5000 characters' : null;
        },
      ),
      const SizedBox(height: 16),
      const Divider(),
      const SizedBox(height: 12),
      Text('Price and condition', style: _heading(context)),
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, area) {
        final price = TextFormField(
          controller: _price, enabled: !_saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Price per item', prefixText: '₪ '),
          validator: (v) {
            final input = (v ?? '').trim();
            final number = num.tryParse(input);
            if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input) ||
                number == null || number < .01 || number > 9999999999.99) {
              return 'Enter a valid price (up to 2 decimals)';
            }
            return null;
          },
        );
        final quantity = TextFormField(
          controller: _quantity, enabled: !_saving,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Available quantity'),
          validator: (v) {
            final n = int.tryParse((v ?? '').trim());
            return n == null || n < 1 || n > 10000 ? 'Enter 1–10000' : null;
          },
        );
        return area.maxWidth >= 440
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: price), const SizedBox(width: 16), Expanded(child: quantity)])
          : Column(children: [price, const SizedBox(height: 16), quantity]);
      }),
      const SizedBox(height: 20),
      const Text('Condition', style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      Wrap(spacing: 12, runSpacing: 8, children: [
        for (final condition in [('new', 'New'), ('used', 'Used')])
          ChoiceChip(label: Text(condition.$2), selected: _condition == condition.$1,
            selectedColor: EngiColors.accent, showCheckmark: false,
            onSelected: _saving ? null : (_) => setState(() => _condition = condition.$1)),
      ]),
      if (_error != null) ...[
        const SizedBox(height: 16),
        Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
      const SizedBox(height: 24),
      Wrap(alignment: WrapAlignment.end, spacing: 12, runSpacing: 10, children: [
        TextButton(onPressed: _saving ? null : widget.onCancel, child: const Text('Cancel')),
        FilledButton.icon(
          onPressed: _saving || _picking || _loadingCategories || _categoryError != null ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: EngiColors.accent,
            foregroundColor: EngiColors.accentInk),
          icon: _saving ? const SizedBox(width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_outlined),
          label: Text(_saving ? 'Submitting…' : 'Submit for review'),
        ),
      ]),
    ]),
  ));

  Widget _preview(BuildContext context) {
    final name = _title.text.trim();
    final price = _price.text.trim();
    final qty = _quantity.text.trim();
    final amount = num.tryParse(price);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Listing preview', style: _heading(context)),
        const SizedBox(height: 16),
        Container(height: 108, decoration: BoxDecoration(
          color: EngiColors.surface, borderRadius: BorderRadius.circular(8)),
          child: _photos.isEmpty
            ? const Icon(Icons.memory_outlined, size: 46, color: EngiColors.muted)
            : Image.memory(_photos.first.bytes, fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined))),
        const SizedBox(height: 12),
        Text(_selectedCategory?.name ?? 'Student listing',
          style: const TextStyle(color: EngiColors.muted, fontSize: 12)),
        const SizedBox(height: 6),
        Text(name.isEmpty ? 'Your component name' : name, maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(amount == null || !amount.isFinite || amount <= 0
          ? 'Price per item' : EngiProductCard.formatPrice(amount),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: EngiColors.primary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text('${_condition == 'new' ? 'New' : 'Used'} · Qty ${qty.isEmpty ? '—' : qty}',
          maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 10),
        Text(_photos.isEmpty ? 'No photo selected.' : '${_photos.length} photo(s) selected.',
          style: TextStyle(color: EngiColors.muted, fontSize: 12)),
      ])),
      const SizedBox(height: 16),
      _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.fact_check_outlined, color: EngiColors.accentDark),
          SizedBox(width: 8),
          Expanded(child: Text('Before publishing', style: TextStyle(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 12),
        const Text('An administrator reviews your submission. Approved listings appear in the marketplace. You can track the decision in My listings.'),
        const SizedBox(height: 12),
        const Text('Direct seller contact is not available yet.',
          style: TextStyle(color: EngiColors.muted)),
      ])),
    ]);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: EngiColors.surface,
        leading: IconButton(tooltip: 'Back',
          onPressed: _saving ? null : widget.onCancel,
          icon: const Icon(Icons.arrow_back)),
        title: const Text('Sell a component'),
      ),
      body: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: ListView(padding: EdgeInsets.all(
          EngiContent.insetFor(MediaQuery.sizeOf(context).width)), children: [
          Text('Create a listing', style: _heading(context)),
          const SizedBox(height: 6),
          const Text('Share a component with the engineering community.'),
          const SizedBox(height: 24),
          LayoutBuilder(builder: (context, area) {
            if (area.maxWidth >= 760) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 7, child: _form(context)),
                const SizedBox(width: 20),
                Expanded(flex: 4, child: _preview(context)),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _form(context), const SizedBox(height: 16), _preview(context),
            ]);
          }),
        ]),
      )),
    ),
  );
}
