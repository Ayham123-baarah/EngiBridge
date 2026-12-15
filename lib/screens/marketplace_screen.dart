import '../l10n/engi_localization.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../design_system/widgets/engi_notice.dart';
import '../design_system/widgets/engi_skeleton_rows.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_back_to_top.dart';
import 'package:file_selector/file_selector.dart';

import '../models/listing_photo.dart';
import '../models/listing_category.dart';
import '../design_system/widgets/private_listing_photo.dart';
import '../services/auth_session.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../design_system/widgets/engi_browse_layout.dart';
import '../design_system/widgets/engi_workspace_modal.dart';
import '../models/marketplace_listing.dart';
import '../services/marketplace_repository.dart';

TextStyle? _heading(BuildContext context) =>
    Theme.of(context).textTheme.headlineSmall?.copyWith(
      fontFamily: 'EngiSerif', color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w700,
    );

Widget _panel(Widget child) => Builder(builder: (context) => Card(
  color: Theme.of(context).brightness == Brightness.dark ? Theme.of(context).colorScheme.surface : const Color(0xFFFFFBF3),
  margin: EdgeInsets.zero,
  child: Padding(padding: const EdgeInsets.all(20), child: child),
));

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key, this.openCreate = false,
    this.repository = const MarketplaceRepository(), this.embedded = false,
    this.workspaceRightInset, this.searchQuery = '', this.workspaceCategories = const {}, this.onClearWorkspaceSearch,
    this.active = true, this.refreshVersion = 0, this.onListingsChanged, this.compactWorkspace = false, this.creationDraft});

  final bool openCreate;
  final bool active;
  final int refreshVersion;
  final VoidCallback? onListingsChanged;
  final bool embedded;
  final bool compactWorkspace;
  final ListingEditorDraft? creationDraft;
  final double? workspaceRightInset;
  final String searchQuery;
  final VoidCallback? onClearWorkspaceSearch;
  final Map<int, (String, IconData)> workspaceCategories;
  final MarketplaceRepository repository;

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  Future<List<MarketplaceListing>>? _myListings;
  List<MarketplaceListing>? _cachedListings;
  DateTime? _loadedAt;
  int _request = 0;
  String _filter = 'all';
  late bool _creating;
  MarketplaceListing? _editing;
  bool _mutating = false;
  int? _workspaceCategory;
  bool _showWorkspaceFilters = false;
  final _workspaceScroll = ScrollController();
  final _newDraft = ListingEditorDraft();
  final _editDrafts = <String, ListingEditorDraft>{};
  final _workspaceSidebarScroll = ScrollController();

  @override
  void dispose() {
    _workspaceScroll.dispose();
    _workspaceSidebarScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MarketplaceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_creating && (oldWidget.refreshVersion != widget.refreshVersion ||
        (!oldWidget.active && widget.active && (_loadedAt == null ||
          DateTime.now().difference(_loadedAt!) >= const Duration(minutes: 1))))) {
      _reload();
    }
    if (oldWidget.searchQuery != widget.searchQuery) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _workspaceScroll.hasClients) _workspaceScroll.jumpTo(0);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _creating = widget.openCreate;
    if (!_creating) _reload();
  }

  void _reload() {
    final request = ++_request;
    _myListings = widget.repository.getMyListings().then((rows) {
      if (mounted && request == _request) {
        _cachedListings = rows;
        _loadedAt = DateTime.now();
      }
      return rows;
    });
  }

  void _showListings() => setState(() {
    _creating = false;
    _editing = null;
    _filter = 'all';
    _reload();
  });

  void _submitted(MarketplaceListing listing) {
    _showListings();
    widget.onListingsChanged?.call();
    EngiNotice.show(context, 'Listing submitted for admin review.', kind: EngiNoticeKind.success);
  }

  void _edit(MarketplaceListing listing) {
    if (widget.workspaceRightInset != null || widget.embedded) {
      _openWorkspaceForm(listing);
      return;
    }
    setState(() {
      _editing = listing;
      _creating = true;
    });
  }

  Future<void> _openWorkspaceForm([MarketplaceListing? listing]) async {
    final draft = listing == null ? widget.creationDraft ?? _newDraft
      : _editDrafts.putIfAbsent(listing.id, ListingEditorDraft.new);
    final changed = await showEngiWorkspaceModal<bool>(context, title: listing == null ? 'Sell a component' : 'Edit listing', maxWidth: 820, maxHeight: 760,
      builder: (routeContext) => CreateListingPage(
        modal: true, draft: draft,
        repository: widget.repository, existing: listing,
        onSubmitted: (_) => Navigator.of(routeContext).pop(true),
        onEdited: () => Navigator.of(routeContext).pop(true),
        onCancel: () => Navigator.of(routeContext).pop(false),
      ),
    );
    if (!mounted || changed != true) return;
    setState(_reload);
    widget.onListingsChanged?.call();
    if (listing == null) {
      EngiNotice.show(context, 'Listing submitted for admin review.', kind: EngiNoticeKind.success);
    }
  }

  Future<void> _changeAvailability(MarketplaceListing listing, {required bool sold}) async {
    if (_mutating) return;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: EngiText(sold ? 'Mark as sold?' : 'Remove listing?'),
      content: Text(sold
        ? 'This marks all remaining units as sold and removes the listing from the marketplace.'
        : 'This removes the listing from the marketplace and your listings.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true),
          child: EngiText(sold ? 'Mark as sold' : 'Remove listing')),
      ],
    ));
    if (!mounted || confirmed != true || _mutating) return;
    setState(() => _mutating = true);
    String message;
    var kind = EngiNoticeKind.success;
    try {
      if (sold) {
        await widget.repository.markSold(listing);
      } else {
        await widget.repository.archiveListing(listing);
      }
      message = sold ? 'Listing marked as sold.' : 'Listing removed.';
    } on AuthApiException catch (e) {
      kind = EngiNoticeKind.error;
      message = e.message;
    } catch (_) {
      kind = EngiNoticeKind.error;
      message = 'Could not update the listing. Try again.';
    }
    if (!mounted) return;
    setState(() { _mutating = false; _reload(); });
    if (kind == EngiNoticeKind.success) widget.onListingsChanged?.call();
    EngiNotice.show(context, message, kind: kind);
  }

  Future<void> _updateStock(MarketplaceListing listing) async {
    if (_mutating) return;
    final viewer=authSession.user;
    final form=GlobalKey<FormState>();
    var quantity=listing.quantityAvailable;
    final chosen=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(ctx.isArabic?'تحديث الكمية':'Update stock'),
      content:SizedBox(width:380,child:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(ctx.isArabic?'أدخل عدد القطع المتبقية. الصفر يعني أن القطعة نفدت.':
            'Enter the remaining units. Zero marks the listing sold. Restocking makes an approved listing public again.'),
          const SizedBox(height:12),
          TextFormField(initialValue:quantity.toString(),keyboardType:TextInputType.number,
            decoration:InputDecoration(labelText:ctx.isArabic?'الكمية المتبقية':'Remaining quantity'),
            validator:(value){
              final n=int.tryParse(value?.trim()??'');
              if(n==null || n<0 || n>10000 || (listing.availability=='sold' && n==0)) {
                return ctx.isArabic?'أدخل كمية صالحة':'Enter a valid quantity';
              }
              return null;
            },onSaved:(value)=>quantity=int.parse(value!.trim())),
        ]))),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const EngiText('Cancel')),
        FilledButton(onPressed:(){if(form.currentState?.validate()==true){
          form.currentState!.save();Navigator.pop(ctx,quantity);
        }},child:Text(ctx.isArabic?'حفظ':'Save')),
      ],
    ));
    if (!mounted || !identical(viewer,authSession.user) || chosen==null || _mutating) return;
    setState(()=>_mutating=true);
    var success=false;
    try {await widget.repository.updateStock(listing,chosen);success=true;}
    catch (_) { /* Refresh stale stock before another attempt. */ }
    if (!mounted || !identical(viewer,authSession.user)) return;
    setState((){_mutating=false;_reload();});
    if(success) {widget.onListingsChanged?.call();}
    EngiNotice.show(context,success
      ? (context.isArabic?'تم تحديث الكمية.':'Stock updated.')
      : (context.isArabic?'تعذر تحديث الكمية. حاول مجدداً.':'Unable to update stock. Please retry.'),
      kind:success?EngiNoticeKind.success:EngiNoticeKind.error);
  }

  Widget _listing(MarketplaceListing listing, {VoidCallback? beforeAction}) {
    final (label, color, icon) = switch (listing.displayStatus) {
      'sold' => ('Sold', EngiColors.muted, Icons.sell_outlined),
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
              Flexible(child: EngiText(label,
                style: TextStyle(color: color, fontWeight: FontWeight.w600))),
            ])),
        ),
      ]),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 76, height: 76, child: DecoratedBox(
          decoration: BoxDecoration(color: EngiColors.surface, borderRadius: BorderRadius.circular(8)),
          child: listing.imageUrls.isEmpty
            ? const Icon(Icons.memory_outlined, color: EngiColors.muted)
            : PrivateListingPhoto(path: listing.imageUrls.first),
        )),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(listing.title, style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 12, runSpacing: 4, children: [
            Text('${EngiProductCard.formatPrice(listing.priceIls)} per item',
              style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
            Text('${context.tr('Quantity')}: ${listing.quantityAvailable}'),
            EngiText(listing.itemCondition == 'new' ? 'New' : 'Used'),
          ]),
          if (listing.createdAt != null)
            Text('Listed ${MaterialLocalizations.of(context).formatShortDate(listing.createdAt!.toLocal())}',
              style: Theme.of(context).textTheme.bodySmall),
        ])),
      ]),
      const SizedBox(height: 8),
      if (listing.status == 'rejected' && listing.rejectionReason != null) ...[
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 6),
        EngiText('Review feedback', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(listing.rejectionReason!),
      ],
      const Divider(),
      Wrap(spacing: 8, runSpacing: 6, children: [
        if (listing.availability == 'available')
          OutlinedButton.icon(onPressed: _mutating ? null : () { beforeAction?.call(); _edit(listing); },
            icon: const Icon(Icons.edit_outlined), label: const EngiText('Edit')),
        if (listing.status == 'approved')
          OutlinedButton.icon(onPressed:_mutating?null:(){beforeAction?.call();_updateStock(listing);},
            icon:const Icon(Icons.inventory_2_outlined),label:Text(context.isArabic?'تحديث الكمية':'Update stock')),
        if (listing.displayStatus == 'approved')
          OutlinedButton(onPressed: _mutating ? null : () { beforeAction?.call(); _changeAvailability(listing, sold: true); },
            child: const EngiText('Mark as sold')),
        TextButton.icon(onPressed: _mutating ? null : () { beforeAction?.call(); _changeAvailability(listing, sold: false); },
          icon: const Icon(Icons.delete_outline), label: const EngiText('Remove'),
          style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error)),
      ]),
    ]));
  }

  void _previewListing(MarketplaceListing listing) {
    showDialog<void>(context: context, builder: (dialogContext) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(alignment: AlignmentDirectional.centerEnd, child: IconButton(
            tooltip: 'Close', onPressed: () => Navigator.pop(dialogContext),
            icon: const Icon(Icons.close))),
          _listing(listing, beforeAction: () => Navigator.pop(dialogContext)),
        ])),
      ),
    ));
  }

  Widget _listingCard(MarketplaceListing listing) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (label, color) = switch (listing.displayStatus) {
      'sold' => ('Sold', EngiColors.muted),
      'pending' => ('Pending review', const Color(0xFF825510)),
      'approved' => ('Published', EngiColors.accentDark),
      'rejected' => ('Rejected', scheme.error),
      _ => (listing.status, EngiColors.muted),
    };
    return EngiBrowseCard(
      onTap: () => _previewListing(listing),
      media: ColoredBox(color: Colors.white, child: Stack(fit: StackFit.expand, children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 30, 4, 4),
          child: listing.imageUrls.isEmpty
            ? const Center(child: Icon(Icons.memory_outlined, size: 40, color: EngiColors.muted))
            : PrivateListingPhoto(path: listing.imageUrls.first)),
        PositionedDirectional(start: 7, top: 8, end: 48, child: Align(alignment: AlignmentDirectional.centerStart,
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
            child: EngiText(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w600))))),
        PositionedDirectional(end: 2, top: 2, child: SizedBox(width: 36, height: 36,
          child: Material(color: EngiColors.surface, shape: const CircleBorder(),
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero, iconSize: 18, enabled: !_mutating,
              tooltip: context.tr('Manage listing'), icon: const Icon(Icons.more_horiz),
              onSelected: (action) {
                if (action == 'preview') {
                  _previewListing(listing);
                } else if (action == 'edit') {
                  _edit(listing);
                } else if (action == 'stock') {
                  _updateStock(listing);
                } else if (action == 'sold') {
                  _changeAvailability(listing, sold: true);
                } else if (action == 'remove') {
                  _changeAvailability(listing, sold: false);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'preview', child: EngiText('Preview listing')),
                if (listing.availability == 'available')
                  const PopupMenuItem(value: 'edit', child: EngiText('Edit')),
                if (listing.status == 'approved')
                  PopupMenuItem(value:'stock',child:Text(context.isArabic?'تحديث الكمية':'Update stock')),
                if (listing.displayStatus == 'approved')
                  const PopupMenuItem(value: 'sold', child: EngiText('Mark as sold')),
                const PopupMenuDivider(),
                PopupMenuItem(value: 'remove', child: EngiText('Remove', style: TextStyle(color: scheme.error))),
              ],
            ),
          ),
        )),
      ])),
      body: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        EngiText(widget.workspaceCategories[listing.categoryId]?.$1 ?? (listing.itemCondition == 'new' ? 'New component' : 'Used component'),
          style: EngiBrowseCard.categoryStyle(context), maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 5),
        Text(listing.title, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: EngiBrowseCard.titleStyle(context)),
        const SizedBox(height: 4),
        Text('${context.tr('Quantity')}: ${listing.quantityAvailable}', style: theme.textTheme.bodySmall),
        if (listing.displayStatus == 'rejected' && listing.rejectionReason != null)
          EngiText('Review feedback available', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.error)),
      ]),
      footer: LayoutBuilder(builder: (context, area) {
        final price = Text(EngiProductCard.formatPrice(listing.priceIls),
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800));
        final action = EngiBrowseCard.details(() => _previewListing(listing), showArrow: false);
        if (area.maxWidth < 165 || MediaQuery.textScalerOf(context).scale(14) > 20) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            price, Align(alignment: AlignmentDirectional.centerEnd, child: action),
          ]);
        }
        return Row(children: [Expanded(child: price), const SizedBox(width: 6), action]);
      }),
    );
  }

  Widget _listings(BuildContext context) => FutureBuilder<List<MarketplaceListing>>(
    future: _myListings,
    builder: (context, snapshot) {
      final cached = _cachedListings ?? snapshot.data;
      final refreshing = snapshot.connectionState != ConnectionState.done;
      if (refreshing && cached == null) {
        return const EngiSkeletonRows();
      }
      if (snapshot.hasError && cached == null) {
        return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const EngiText('Could not load your listings.'),
          TextButton.icon(onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh), label: const EngiText('Try again')),
        ]));
      }
      final listings = cached ?? [];
      final visible = listings.where((l) => _filter == 'all' || l.displayStatus == _filter);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (refreshing) const LinearProgressIndicator(minHeight: 2),
        if (snapshot.hasError) TextButton(onPressed: () => setState(_reload),
          child: const EngiText('Could not refresh listings. Try again')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final entry in [('all', 'All'), ('pending', 'Pending'),
            ('approved', 'Published'), ('rejected', 'Rejected'), ('sold', 'Sold')])
            ChoiceChip(
              label: Text('${entry.$2}  ${entry.$1 == 'all' ? listings.length : listings.where((l) => l.displayStatus == entry.$1).length}'),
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
            EngiText(listings.isEmpty ? 'No listings yet' : 'No listings in this status',
              style: Theme.of(context).textTheme.titleMedium),
            if (listings.isEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () { if (widget.embedded) { _openWorkspaceForm(); } else { setState(() => _creating = true); } },
                child: const EngiText('Create your first listing')),
            ],
          ]))
        else
          LayoutBuilder(builder: (context, area) {
            final columns = EngiBrowseMetrics.columns(area.maxWidth);
            final rows = visible.toList();
            return GridView.builder(
              shrinkWrap: true, primary: false, physics: const NeverScrollableScrollPhysics(),
              itemCount: rows.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns, mainAxisSpacing: EngiBrowseMetrics.gap,
                crossAxisSpacing: EngiBrowseMetrics.gap,
                mainAxisExtent: EngiBrowseMetrics.cardHeight(context, EngiBrowseMetrics.cardWidth(area.maxWidth))),
              itemBuilder: (_, index) => KeyedSubtree(key: ValueKey(rows[index].id), child: _listingCard(rows[index])),
            );
          }),
      ]);
    },
  );

  Widget _statusSummary(List<MarketplaceListing> listings) {
    final scheme = Theme.of(context).colorScheme;
    final entries = [
      ('all', 'All listings', scheme.primary),
      ('approved', 'Published', scheme.secondary),
      ('pending', 'Pending', const Color(0xFF825510)),
      ('rejected', 'Rejected', scheme.error),
      ('sold', 'Sold', scheme.onSurfaceVariant),
    ];
    return LayoutBuilder(builder: (context, area) {
      final cols = area.maxWidth >= 680 ? 5 : area.maxWidth >= 360 ? 3 : 2;
      final width = (area.maxWidth - (cols - 1) * 8) / cols;
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (final entry in entries)
          SizedBox(width: width, child: Semantics(
            selected: _filter == entry.$1, button: true,
            child: Material(
              color: _filter == entry.$1 ? EngiColors.accent.withValues(alpha: .12) : Theme.of(context).colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: _filter == entry.$1 ? scheme.secondary : scheme.outlineVariant)),
              child: InkWell(key: ValueKey('listing-status-${entry.$1}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _filter = entry.$1),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${entry.$1 == 'all' ? listings.length : listings.where((l) => l.displayStatus == entry.$1).length}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: entry.$3, fontWeight: FontWeight.w700)),
                    EngiText(entry.$2, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: entry.$3)),
                  ])),
              ),
            ),
          )),
      ]);
    });
  }

  Widget _workspace() => FutureBuilder<List<MarketplaceListing>>(
    future: _myListings,
    builder: (context, snapshot) {
      final refreshing = snapshot.connectionState != ConnectionState.done;
      final cached = _cachedListings ?? snapshot.data;
      final loading = refreshing && cached == null;
      final listings = cached ?? [];
      final query = widget.searchQuery.trim().toLowerCase();
      final category = widget.workspaceCategories.containsKey(_workspaceCategory)
        ? _workspaceCategory : null;
      final visible = listings.where((listing) =>
        (category == null || listing.categoryId == category) &&
        (_filter == 'all' || listing.displayStatus == _filter) &&
        (query.isEmpty || [
          listing.title, listing.description, listing.itemCondition,
          widget.workspaceCategories[listing.categoryId]?.$1 ?? '',
        ].any((value) => value.toLowerCase().contains(query)))).toList();
      final sidebar = EngiBrowseSidebar(quiet: widget.compactWorkspace, title: 'Categories', children: [
        EngiBrowseCategoryTile(compact: widget.compactWorkspace, label: 'All components', icon: Icons.grid_view,
          count: loading || snapshot.hasError ? null : listings.length,
          selected: category == null,
          onTap: () => _selectWorkspaceCategory(null)),
        for (final entry in widget.workspaceCategories.entries)
          if (!widget.compactWorkspace || loading || snapshot.hasError || category == entry.key || listings.any((l) => l.categoryId == entry.key))
          EngiBrowseCategoryTile(compact: widget.compactWorkspace, label: entry.value.$1, icon: entry.value.$2,
            count: loading || snapshot.hasError ? null : listings.where((l) => l.categoryId == entry.key).length,
            selected: category == entry.key,
            onTap: () => _selectWorkspaceCategory(entry.key)),
      ]);
      return LayoutBuilder(builder: (context, area) {
        final inset = widget.workspaceRightInset!;
        final width = area.maxWidth - inset;
        final desktop = EngiBrowseMetrics.desktop(width);
        final theme = Theme.of(context);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (desktop) ...[
            SizedBox(width: widget.compactWorkspace ? EngiMarketplaceMetrics.sidebarWidth(width) : EngiBrowseMetrics.sidebarWidth(width), child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: SingleChildScrollView(controller: _workspaceSidebarScroll,
                primary: false, padding: const EdgeInsets.only(bottom: 20), child: sidebar),
            )),
            SizedBox(width: widget.compactWorkspace ? EngiMarketplaceMetrics.sidebarGap : EngiBrowseMetrics.sidebarGap),
          ],
          Expanded(child: EngiBackToTop(controller: _workspaceScroll, child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: Scrollbar(controller: _workspaceScroll, thumbVisibility: desktop,
              scrollbarOrientation: context.isArabic ? ScrollbarOrientation.left : ScrollbarOrientation.right,
              child: SingleChildScrollView(controller: _workspaceScroll, primary: false,
                padding: EdgeInsetsDirectional.only(end: inset, bottom: 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (!desktop) ...[
                    OutlinedButton.icon(onPressed: () => setState(() => _showWorkspaceFilters = !_showWorkspaceFilters),
                      icon: const Icon(Icons.tune),
                      label: EngiText(_showWorkspaceFilters ? 'Hide categories & filters' : 'Categories & filters')),
                    if (_showWorkspaceFilters) ...[const SizedBox(height: 8), sidebar],
                    const SizedBox(height: 12),
                  ],
                  Padding(padding: EdgeInsets.only(top: widget.compactWorkspace ? 8 : 6), child: Wrap(
                    alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12, runSpacing: 8, children: [
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        EngiText('Your listings', style: (widget.compactWorkspace ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)?.copyWith(
                          fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
                        if (!loading && !snapshot.hasError)
                          Text(context.isArabic ? 'عدد الإعلانات: ${visible.length}' : '${visible.length} ${visible.length == 1 ? 'listing' : 'listings'} shown',
                            style: theme.textTheme.bodySmall),
                      ]),
                      if (widget.compactWorkspace) PopupMenuButton<String>(
                        tooltip: 'Listing actions',
                        onSelected: (_) => setState(_reload),
                        itemBuilder: (_) => [PopupMenuItem(value: 'refresh', enabled: !refreshing,
                          child: const EngiText('Refresh listings'))],
                        icon: const Icon(Icons.more_horiz),
                      ) else Row(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(width: 176, child: EngiBrowseSelect<String>(
                          label: 'Status', value: _filter,
                          items: [
                            for (final entry in [('all', 'All statuses'), ('pending', 'Pending'),
                              ('approved', 'Published'), ('rejected', 'Rejected'), ('sold', 'Sold')])
                              DropdownMenuItem(value: entry.$1, child: Text(
                                entry.$1 == 'all' ? entry.$2 : '${entry.$2} (${listings.where((l) => l.displayStatus == entry.$1).length})',
                                overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (value) {
                            if (value != null) setState(() => _filter = value);
                          },
                        )),
                        const SizedBox(width: 4),
                        IconButton(tooltip: 'Refresh listings', onPressed: refreshing ? null : () => setState(_reload),
                          icon: const Icon(Icons.refresh)),
                      ]),
                    ],
                  )),
                  if (widget.compactWorkspace && !loading && cached != null) ...[
                    const SizedBox(height: 10),
                    _statusSummary(listings),
                  ],
                  if (category != null || _filter != 'all' || query.isNotEmpty)
                    Align(alignment: AlignmentDirectional.centerStart, child: TextButton(
                      onPressed: () {
                        setState(() { _filter = 'all'; _workspaceCategory = null; });
                        widget.onClearWorkspaceSearch?.call();
                      },
                      child: const EngiText('Reset filters'))),
                  const SizedBox(height: 12),
                  if (refreshing && !loading)
                    const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2)),
                  if (snapshot.hasError) _panel(Column(children: [
                    const EngiText('Could not load your listings.'),
                    TextButton(onPressed: () => setState(_reload), child: const EngiText('Try again')),
                  ])),
                  if (loading) const EngiSkeletonRows()
                  else if (visible.isEmpty && !snapshot.hasError) _panel(Column(children: [
                    const Icon(Icons.inventory_2_outlined, size: 36),
                    const SizedBox(height: 12),
                    EngiText(listings.isEmpty ? 'No listings yet' : 'No matching listings.'),
                    if (listings.isEmpty) TextButton(onPressed: () => _openWorkspaceForm(),
                      child: const EngiText('Create your first listing')),
                  ]))
                  else if (visible.isNotEmpty) LayoutBuilder(builder: (context, grid) => GridView.builder(
                    shrinkWrap: true, primary: false, physics: const NeverScrollableScrollPhysics(),
                    clipBehavior: Clip.none, itemCount: visible.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: widget.compactWorkspace ? EngiMarketplaceMetrics.columns(grid.maxWidth) : EngiBrowseMetrics.columns(grid.maxWidth),
                      mainAxisSpacing: widget.compactWorkspace ? EngiMarketplaceMetrics.gap : EngiBrowseMetrics.gap,
                      crossAxisSpacing: widget.compactWorkspace ? EngiMarketplaceMetrics.gap : EngiBrowseMetrics.gap,
                      mainAxisExtent: widget.compactWorkspace ? EngiMarketplaceMetrics.cardHeight(context, EngiMarketplaceMetrics.cardWidth(grid.maxWidth)) : EngiBrowseMetrics.cardHeight(context, EngiBrowseMetrics.cardWidth(grid.maxWidth))),
                    itemBuilder: (_, index) => KeyedSubtree(key: ValueKey(visible[index].id), child: _listingCard(visible[index])),
                  )),
                ]),
              ),
            ),
          ))),
        ]);
      });
    },
  );

  void _selectWorkspaceCategory(int? category) {
    setState(() { _workspaceCategory = category; _showWorkspaceFilters = false; });
    if (_workspaceScroll.hasClients) _workspaceScroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.workspaceRightInset != null) return _workspace();
    if (_creating) {
      return CreateListingPage(
        repository: widget.repository,
        existing: _editing,
        embedded: widget.embedded,
        onSubmitted: _submitted,
        onEdited: () {
          _showListings();
          widget.onListingsChanged?.call();
        },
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
      appBar: widget.embedded ? null : AppBar(
        title: const EngiText('My listings'),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [IconButton(tooltip: 'Refresh listings',
          onPressed: () => setState(_reload), icon: const Icon(Icons.refresh))],
      ),
      body: EngiPageScroll(maxWidth: 1000, showBackToTop: true, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LayoutBuilder(builder: (context, area) {
            final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              EngiText('Your listings', style: _heading(context)),
              const SizedBox(height: 6),
              const EngiText('Track your submissions and their review status.'),
            ]);
            final action = EngiBrowseAction(label: 'Create listing',
              onPressed: () { if (widget.embedded) { _openWorkspaceForm(); } else { setState(() => _creating = true); } });
            final actions = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (widget.embedded) IconButton(tooltip: 'Refresh listings',
                onPressed: () => setState(_reload), icon: const Icon(Icons.refresh)),
              action,
            ]);
            return area.maxWidth >= 620
              ? Row(children: [Expanded(child: copy), const SizedBox(width: 12), actions])
              : Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [copy, const SizedBox(height: 12), actions]);
          }),
          const SizedBox(height: 24),
          _listings(context),
        ]),
      ),
    );
  }
}

/// Session-local listing draft. Raw photo bytes stay in memory and are never
/// uploaded until the seller explicitly submits the listing.
class ListingEditorDraft {
  ({
    String? owner, int? revision, String title, String description, String price, String quantity,
    String condition, int? category, int? subcategory, int step,
    List<ListingPhoto> photos, List<String> retained, List<Object> ordered,
    List<(String, String)> specs,
  })? _snapshot;

  void clear() => _snapshot = null;
}

class CreateListingPage extends StatefulWidget {
  const CreateListingPage({super.key, required this.repository,
    required this.onSubmitted, required this.onCancel, this.pickFiles,
    this.existing, this.onEdited, this.embedded = false, this.modal = false, this.draft});

  final MarketplaceRepository repository;
  final ValueChanged<MarketplaceListing> onSubmitted;
  final VoidCallback onCancel;
  final Future<List<XFile>> Function()? pickFiles;
  final MarketplaceListing? existing;
  final VoidCallback? onEdited;
  final bool embedded, modal;
  final ListingEditorDraft? draft;

  @override
  State<CreateListingPage> createState() => _CreateListingPageState();
}

class _SpecificationEntry {
  _SpecificationEntry({this.name = '', this.value = ''});
  String name;
  String value;

  factory _SpecificationEntry.fromStored(String text) {
    final separator = text.indexOf(':');
    return separator < 0
      ? _SpecificationEntry(name: text)
      : _SpecificationEntry(name: text.substring(0, separator).trim(),
          value: text.substring(separator + 1).trim());
  }

  bool get empty => name.trim().isEmpty && value.trim().isEmpty;
  String get serialized => '${name.trim()}: ${value.trim()}';
}

class _CreateListingPageState extends State<CreateListingPage> {
  final _formKey = GlobalKey<FormState>();
  final _mediaKey = GlobalKey<FormState>();
  int _step = 0;
  static const _steps = ['Component information', 'Photos & specifications', 'Review listing'];
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _specRows = <_SpecificationEntry>[];
  final List<Object> _ordered = [];
  bool _dirty = false;
  bool _leaving = false, _confirmingClose = false;
  List<String> get _specifications => _specRows.where((row) => !row.empty)
    .map((row) => row.serialized).toList();
  List<int> get _photoOrder => _ordered.map((item) => item is String ? _retained.indexOf(item) : _retained.length + _photos.indexOf(item as ListingPhoto)).toList();
  String _condition = 'used';
  bool _saving = false;
  bool _picking = false;
  final List<ListingPhoto> _photos = [];
  final List<String> _retained = [];
  int get _photoCount => _photos.length + _retained.length;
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
    final existing = widget.existing;
    if (existing != null) {
      _title.text = existing.title;
      _description.text = existing.description;
      _price.text = existing.priceIls.toStringAsFixed(2);
      _quantity.text = existing.quantityAvailable.toString();
      _condition = existing.itemCondition;
      _categoryId = existing.categoryId;
      _subcategoryId = existing.subcategoryId;
      _retained.addAll(existing.imageUrls);
      _ordered.addAll(existing.imageUrls);
      _specRows.addAll(existing.specifications.map(_SpecificationEntry.fromStored));
    }
    final draft = widget.draft?._snapshot;
    if (draft != null && draft.owner == authSession.user?.id && draft.revision == existing?.revision) {
      _title.text = draft.title;
      _description.text = draft.description;
      _price.text = draft.price;
      _quantity.text = draft.quantity;
      _condition = draft.condition;
      _categoryId = draft.category;
      _subcategoryId = draft.subcategory;
      _step = draft.step;
      _photos..clear()..addAll(draft.photos);
      _retained..clear()..addAll(draft.retained);
      _ordered..clear()..addAll(draft.ordered);
      _specRows..clear()..addAll(draft.specs.map((row) => _SpecificationEntry(name: row.$1, value: row.$2)));
      _dirty = true;
    } else {
      widget.draft?.clear();
    }
    if (_specRows.isEmpty) _specRows.add(_SpecificationEntry());
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() { _loadingCategories = true; _categoryError = null; });
    try {
      final categories = await widget.repository.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        if (!categories.any((c) => c.id == _categoryId)) _categoryId = null;
        if (!(_selectedCategory?.subcategories.any((s) => s.id == _subcategoryId) ?? false)) {
          _subcategoryId = null;
        }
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
          TextButton(onPressed: _loadCategories, child: const EngiText('Retry categories')),
        ],
      );
    }
    final subs = _selectedCategory?.subcategories ?? [];
    final category = DropdownButtonFormField<int>(
        key: const ValueKey('listing-category'),
        initialValue: _categoryId, isExpanded: true,
        decoration: InputDecoration(labelText: context.tr('Category')),
        hint: const EngiText('Select category'),
        items: [
          for (final c in _categories ?? <ListingCategory>[])
            DropdownMenuItem(value: c.id, child: EngiText(c.name, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: _saving ? null : (id) => setState(() {
          _categoryId = id;
          _subcategoryId = null;
        }),
        validator: (value) => value == null ? context.tr('Select a category') : null,
      );
    final subcategory = subs.isEmpty ? null : DropdownButtonFormField<int>(
          key: ValueKey('listing-subcategory-$_categoryId'),
          initialValue: _subcategoryId, isExpanded: true,
          decoration: InputDecoration(labelText: context.tr('Subcategory')),
          hint: const EngiText('Select subcategory'),
          items: [
            for (final sub in subs)
              DropdownMenuItem(value: sub.id, child: EngiText(sub.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _saving ? null : (id) => setState(() => _subcategoryId = id),
          validator: (value) => value == null ? 'Select a subcategory' : null,
        );
    return LayoutBuilder(builder: (context, area) {
      if (widget.modal && area.maxWidth >= 480 && subcategory != null) {
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: category), const SizedBox(width: 12), Expanded(child: subcategory),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        category,
        if (subcategory != null) ...[const SizedBox(height: 12), subcategory],
        if (_selectedCategory != null && subs.isEmpty && !widget.modal)
          const Padding(padding: EdgeInsets.only(top: 8), child: EngiText('No subcategories for this category.')),
      ]);
    });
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
    if (_picking || _saving || _photoCount >= ListingPhoto.maxCount) return;
    setState(() { _picking = true; _photoError = null; });
    try {
      final files = await (widget.pickFiles?.call() ?? openFiles(acceptedTypeGroups: const [
        XTypeGroup(label: 'Component photos',
          extensions: ['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif', 'avif', 'tif', 'tiff', 'gif', 'bmp'],
          mimeTypes: ['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif',
            'image/avif', 'image/tiff', 'image/gif', 'image/bmp'],
          uniformTypeIdentifiers: ['public.image']),
      ]));
      if (files.length + _photoCount > ListingPhoto.maxCount) {
        throw const FormatException('Choose no more than five photos in total.');
      }
      final picked = <ListingPhoto>[];
      for (final file in files) {
        if (await file.length() > ListingPhoto.maxBytes) {
          throw FormatException('${file.name}: each photo must be at most 25 MiB.');
        }
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty || bytes.length > ListingPhoto.maxBytes) {
          throw FormatException('${file.name}: choose a nonempty photo of at most 25 MiB.');
        }
        picked.add(await _preparePhoto(ListingPhoto(name: file.name, bytes: bytes)));
      }
      if (mounted && picked.isNotEmpty) setState(() { _photos.addAll(picked); _ordered.addAll(picked); _dirty = true; _error = null; });
    } on FormatException catch (e) {
      if (mounted) setState(() => _photoError = e.message);
    } catch (_) {
      if (mounted) setState(() => _photoError = 'Could not select photos.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  // Native/browser codecs can sometimes open formats the server cannot.
  // Keep original bytes if the platform cannot decode a still photo.
  Future<ListingPhoto> _preparePhoto(ListingPhoto photo) async {
    final extension = photo.name.toLowerCase().split('.').last;
    if (!['heic', 'heif', 'bmp'].contains(extension)) return photo;
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(photo.bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final width = descriptor.width;
      final height = descriptor.height;
      if (width * height > 64000000) return photo;
      final longest = width > height ? width : height;
      final ratio = longest > 1600 ? 1600 / longest : 1.0;
      codec = await descriptor.instantiateCodec(
        targetWidth: (width * ratio).round().clamp(1, 1600),
        targetHeight: (height * ratio).round().clamp(1, 1600));
      if (codec.frameCount != 1) return photo;
      image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null || png.lengthInBytes > ListingPhoto.maxBytes) return photo;
      return ListingPhoto(name: '${photo.name}.png',
        bytes: png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
    } catch (_) {
      return photo;
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  Widget _photo(Object item) => item is String ? PrivateListingPhoto(path: item)
    : Image.memory((item as ListingPhoto).bytes, fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined));

  void _movePhoto(int from, int to) {
    setState(() { final item = _ordered.removeAt(from); _ordered.insert(to, item); _dirty = true; });
  }

  void _removePhoto(int index) {
    setState(() {
      final item = _ordered.removeAt(index);
      if (item is String) { _retained.remove(item); } else { _photos.remove(item); }
      _dirty = true;
      _error = null;
      _photoError = null;
    });
  }

  void _saveLocalDraft() {
    widget.draft?._snapshot = (
      owner: authSession.user?.id, revision: widget.existing?.revision,
      title: _title.text, description: _description.text, price: _price.text, quantity: _quantity.text,
      condition: _condition, category: _categoryId, subcategory: _subcategoryId, step: _step,
      photos: List.of(_photos), retained: List.of(_retained), ordered: List.of(_ordered),
      specs: _specRows.map((row) => (row.name, row.value)).toList(),
    );
  }

  Future<void> _cancel() async {
    if (_saving || _picking || _leaving || _confirmingClose) return;
    if (_dirty) {
      _confirmingClose = true;
      String? decision;
      try {
        decision = await showDialog<String>(context: context, builder: (context) => AlertDialog(
          title: const EngiText('Discard changes?'),
          content: Text(widget.draft == null ? 'Your unsaved listing changes will be lost.'
            : 'You can keep a temporary draft in this session, discard changes, or continue editing. Drafts are not uploaded.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const EngiText('Keep editing')),
            TextButton(onPressed: () => Navigator.pop(context, 'discard'), child: const EngiText('Discard')),
            if (widget.draft != null) FilledButton(onPressed: () => Navigator.pop(context, 'draft'), child: const EngiText('Save draft & close')),
          ],
        ));
      } finally {
        _confirmingClose = false;
      }
      if (!mounted || decision == null) return;
      if (decision == 'draft') { _saveLocalDraft(); } else { widget.draft?.clear(); }
    }
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) widget.onCancel(); });
  }

  Widget _photoPicker() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    EngiText('Component photos', style: _heading(context)),
    const SizedBox(height: 8),
    Text('$_photoCount/5 · Photos up to 25 MiB each'),
    const EngiText('Photos are resized automatically.'),
    const SizedBox(height: 6),
    const EngiText('Add at least one clear photo. The first photo is your cover.'),
    const SizedBox(height: 12),
    Container(decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12), border: Border.all(color: EngiColors.border)),
      padding: const EdgeInsets.all(16), child: Column(children: [
        const Icon(Icons.cloud_upload_outlined, size: 34, color: EngiColors.accentDark),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _saving || _picking || _photoCount >= ListingPhoto.maxCount ? null : _pickPhotos,
          icon: const Icon(Icons.add_photo_alternate_outlined), label: EngiText(_picking ? 'Selecting…' : 'Add photos')),
      ])),
    const SizedBox(height: 12),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (var i = 0; i < _ordered.length; i++)
        SizedBox(width: 118, child: Column(children: [
          SizedBox(height: 90, width: 118, child: InkWell(onTap: () => showDialog<void>(
            context: context, builder: (context) => Dialog(child: SizedBox(width: 600, height: 440,
              child: InteractiveViewer(child: _photo(_ordered[i]))))), child: _photo(_ordered[i]))),
          if (i == 0) const EngiText('Cover photo')
          else TextButton(onPressed: _saving || _picking ? null : () => _movePhoto(i, 0), child: const EngiText('Set as cover')),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(tooltip: 'Move photo left', visualDensity: VisualDensity.compact,
              onPressed: i == 0 || _saving || _picking ? null : () => _movePhoto(i, i - 1), icon: const Icon(Icons.chevron_left)),
            IconButton(tooltip: 'Remove photo ${i + 1}', visualDensity: VisualDensity.compact,
              onPressed: _saving || _picking ? null : () => _removePhoto(i), icon: const Icon(Icons.delete_outline)),
          ]),
        ])),
      if (_ordered.length < 5) for (var i = _ordered.length; i < 5; i++)
        SizedBox(width: 64, height: 64, child: OutlinedButton(onPressed: _saving || _picking ? null : _pickPhotos,
          style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), child: const Icon(Icons.add_photo_alternate_outlined))),
    ]),
    if (_photoError != null) EngiText(_photoError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    const SizedBox(height: 12),
  ]);

  Future<void> _submit() async {
    if (_saving || _picking || _loadingCategories || _categoryError != null) return;
    if (!_formKey.currentState!.validate() || _selectedCategory == null) {
      if (widget.modal) setState(() => _step = 0);
      return;
    }
    if (widget.modal && !_mediaKey.currentState!.validate()) {
      setState(() => _step = 1);
      return;
    }
    if (_photoCount == 0) {
      setState(() { _photoError = 'Add at least one photo.'; _error = _photoError; if (widget.modal) _step = 1; });
      return;
    }
    setState(() { _saving = true; _error = null; _photoError = null; });
    try {
      final existing = widget.existing;
      if (existing != null) {
        await widget.repository.editListing(listing: existing,
          title: _title.text, description: _description.text, priceIls: _price.text,
          quantityAvailable: int.parse(_quantity.text.trim()), itemCondition: _condition,
          photos: List.of(_photos), retainedImageUrls: List.of(_retained),
          photoOrder: _photoOrder, specifications: _specifications,
          categoryId: _categoryId!, subcategoryId: _subcategoryId);
        if (!mounted) return;
        widget.draft?.clear();
        setState(() { _saving = false; _dirty = false; });
        EngiNotice.show(context, 'Changes submitted for admin review.', kind: EngiNoticeKind.success);
        widget.onEdited?.call();
        return;
      }
      final listing = await widget.repository.createListing(
        title: _title.text, description: _description.text, priceIls: _price.text,
        quantityAvailable: int.parse(_quantity.text.trim()), itemCondition: _condition,
        photos: _ordered.cast<ListingPhoto>().toList(), categoryId: _categoryId!, subcategoryId: _subcategoryId,
        specifications: _specifications,
      );
      if (!mounted) return;
      widget.draft?.clear();
      setState(() { _saving = false; _dirty = false; });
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

  Widget _specificationRow(_SpecificationEntry entry, int index) {
    final name = TextFormField(
      key: ObjectKey(entry),
      initialValue: entry.name, enabled: !_saving,
      decoration: InputDecoration(labelText: context.tr('Specification'),
        hintText: 'e.g. Voltage'),
      onChanged: (value) => entry.name = value,
      validator: (_) {
        if (entry.empty) return null;
        if (entry.name.trim().isEmpty) return 'Enter a name';
        if (entry.name.contains(':')) return 'Do not use a colon';
        return null;
      },
    );
    final value = TextFormField(
      initialValue: entry.value, enabled: !_saving,
      decoration: InputDecoration(labelText: context.tr('Value'), hintText: 'e.g. 5 V'),
      onChanged: (value) => entry.value = value,
      validator: (_) {
        if (entry.empty) return null;
        if (entry.value.trim().isEmpty) return 'Enter a value';
        if (entry.serialized.length > 250) return 'Maximum 250 characters per specification';
        return null;
      },
    );
    final remove = IconButton(
      tooltip: 'Remove specification ${index + 1}',
      onPressed: _saving ? null : () => setState(() {
        _specRows.remove(entry);
        _dirty = true;
      }),
      icon: const Icon(Icons.delete_outline),
    );
    return Padding(
      key: ObjectKey(entry),
      padding: const EdgeInsets.only(bottom: 12),
      child: LayoutBuilder(builder: (context, area) {
        if (area.maxWidth < 400) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: name), remove]),
            const SizedBox(height: 8),
            value,
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: name),
          const SizedBox(width: 10),
          Expanded(child: value),
          remove,
        ]);
      }),
    );
  }

  Widget _specificationEditor() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EngiText('Technical specifications', style: _heading(context)),
      const SizedBox(height: 8),
      const EngiText('Optional — add specifications you know about your component.'),
      const SizedBox(height: 14),
      for (final (index, entry) in _specRows.indexed)
        _specificationRow(entry, index),
      Align(alignment: AlignmentDirectional.centerStart, child: OutlinedButton.icon(
        onPressed: _saving || _specRows.length >= 30 ? null : () => setState(() {
          _specRows.add(_SpecificationEntry());
          _dirty = true;
        }),
        icon: const Icon(Icons.add, size: 18),
        label: const EngiText('Add specification'),
      )),
      if (_specRows.length >= 30) const EngiText('Maximum 30 specifications.'),
    ],
  );

  List<Widget> _informationFields(BuildContext context) => [
      if (!widget.modal) ...[EngiText('Component information', style: _heading(context)), const SizedBox(height: 18)],
      TextFormField(
        controller: _title, enabled: !_saving, maxLength: 120,
        decoration: InputDecoration(labelText: context.tr('Component name'),
          hintText: 'e.g. Arduino Uno R3'),
        validator: (v) {
          final n = (v ?? '').trim().runes.length;
          return n < 5 || n > 120 ? context.tr('Use 5–120 characters') : null;
        },
      ),
      const SizedBox(height: 12),
      _categoryFields(),
      const SizedBox(height: 16),
      if (!widget.modal) ...[
      TextFormField(
        controller: _description, enabled: !_saving,
        minLines: 4, maxLines: 6, maxLength: 5000,
        decoration: InputDecoration(labelText: context.tr('Description'),
          hintText: context.tr('Describe the component, its condition and any known issues.'),
          alignLabelWithHint: true),
        validator: (v) {
          final n = (v ?? '').trim().runes.length;
          return n < 10 || n > 5000 ? context.tr('Use 10–5000 characters') : null;
        },
      ),
        const SizedBox(height: 16), const Divider(), const SizedBox(height: 12),
      ],
      if (!widget.modal) ...[EngiText('Price and condition', style: _heading(context)), const SizedBox(height: 16)],
      LayoutBuilder(builder: (context, area) {
        final price = TextFormField(
          controller: _price, enabled: !_saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: context.tr('Price per item'), prefixText: '₪ '),
          validator: (v) {
            final input = (v ?? '').trim();
            final number = num.tryParse(input);
            if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input) ||
                number == null || number < .01 || number > 9999999999.99) {
              return context.tr('Enter a valid price (up to 2 decimals)');
            }
            return null;
          },
        );
        final quantity = TextFormField(
          controller: _quantity, enabled: !_saving,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: context.tr('Available quantity')),
          validator: (v) {
            final n = int.tryParse((v ?? '').trim());
            return n == null || n < 1 || n > 10000 ? context.tr('Enter 1–10000') : null;
          },
        );
        return area.maxWidth >= 440
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: price), const SizedBox(width: 16), Expanded(child: quantity)])
          : Column(children: [price, const SizedBox(height: 16), quantity]);
      }),
      SizedBox(height: widget.modal ? 10 : 20),
      const EngiText('Condition', style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      Wrap(spacing: 12, runSpacing: 8, children: [
        for (final condition in [('new', 'New'), ('used', 'Used')])
          ChoiceChip(label: EngiText(condition.$2), selected: _condition == condition.$1,
            selectedColor: EngiColors.accent, showCheckmark: false,
            onSelected: _saving ? null : (_) => setState(() { _condition = condition.$1; _dirty = true; })),
      ]),
      if (widget.modal) ...[
        const SizedBox(height: 12),
      TextFormField(
        controller: _description, enabled: !_saving,
        minLines: 2, maxLines: 4, maxLength: 5000,
        decoration: InputDecoration(labelText: context.tr('Description'),
          hintText: context.tr('Describe the component, its condition and any known issues.'),
          alignLabelWithHint: true),
        validator: (v) {
          final n = (v ?? '').trim().runes.length;
          return n < 10 || n > 5000 ? context.tr('Use 10–5000 characters') : null;
        },
      ),
      ],
      SizedBox(height: widget.modal ? 0 : 20),
  ];

  void _advanceStep() {
    if (_saving || _picking) return;
    if (_step == 0 && (_loadingCategories || _categoryError != null ||
        !_formKey.currentState!.validate() || _selectedCategory == null)) {
      return;
    }
    if (_step == 1) {
      if (!_mediaKey.currentState!.validate()) return;
      if (_photoCount == 0) {
        setState(() => _photoError = 'Add at least one photo.');
        return;
      }
    }
    FocusScope.of(context).unfocus();
    setState(() { _step++; _error = null; });
  }

  Widget _wizard(BuildContext context) {
    final theme = Theme.of(context);
    Widget stepPage(int index, Widget child) => ExcludeFocus(excluding: index != _step,
      child: SingleChildScrollView(primary: false,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 16), child: child));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 10), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${context.tr('Step')} ${_step + 1} ${context.tr('of')} ${_steps.length} · ${context.tr(_steps[_step])}',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(children: [
            for (var index = 0; index < _steps.length; index++) ...[
              if (index > 0) const SizedBox(width: 6),
              Expanded(child: Row(children: [
                CircleAvatar(radius: 12, backgroundColor: index <= _step ? EngiColors.accent : theme.colorScheme.surface,
                  foregroundColor: index <= _step ? EngiColors.accentInk : theme.colorScheme.onSurface,
                  child: index < _step ? const Icon(Icons.check, size: 15) : Text('${index + 1}', style: theme.textTheme.labelSmall)),
                const SizedBox(width: 6),
                Expanded(child: EngiText(const ['Information', 'Photos & specs', 'Review'][index],
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: index == _step ? FontWeight.w700 : FontWeight.w400))),
              ])),
            ],
          ]),
        ],
      )),
      const Divider(height: 1),
      Expanded(child: IndexedStack(index: _step, children: [
        stepPage(0, Form(key: _formKey, onChanged: () => setState(() => _dirty = true),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _informationFields(context)))),
        stepPage(1, _panel(Form(key: _mediaKey, onChanged: () => setState(() => _dirty = true),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _photoPicker(), const Divider(), const SizedBox(height: 12), _specificationEditor(),
          ])))),
        stepPage(2, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _preview(context),
          const SizedBox(height: 12),
          _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            EngiText('Description', style: _heading(context)), const SizedBox(height: 8),
            Text(_description.text.trim()),
            if (_specifications.isNotEmpty) ...[
              const Divider(), EngiText('Specifications', style: _heading(context)),
              for (final row in _specifications) Padding(padding: const EdgeInsets.only(top: 6), child: Text(row)),
            ],
          ])),
        ])),
      ])),
      const Divider(height: 1),
      Material(color: theme.colorScheme.surface, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8),
            child: Text(_error!, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: theme.colorScheme.error))),
          if (_saving) const LinearProgressIndicator(),
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8, runSpacing: 8, children: [
            TextButton(onPressed: _saving || _picking ? null : _cancel, child: const EngiText('Cancel')),
            Wrap(spacing: 8, children: [
              if (_step > 0) TextButton(onPressed: _saving || _picking ? null : () {
                FocusScope.of(context).unfocus();
                setState(() { _step--; _error = null; });
              }, child: const EngiText('Back')),
              FilledButton.icon(
                onPressed: _saving || _picking || _loadingCategories || _categoryError != null ? null
                  : _step == 2 ? _submit : _advanceStep,
                style: FilledButton.styleFrom(backgroundColor: EngiColors.accent, foregroundColor: EngiColors.accentInk),
                icon: Icon(_step == 2 ? Icons.send_outlined : Icons.arrow_forward, size: 18),
                label: EngiText(_saving ? 'Submitting…' : _step == 2
                  ? (widget.existing == null ? 'Submit for review' : 'Save and submit for review') : 'Continue'),
              ),
            ]),
          ]),
        ]),
      )),
    ]);
  }

  Widget _form(BuildContext context) => _panel(Form(
    key: _formKey,
    onChanged: () => setState(() => _dirty = true),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _photoPicker(),
      const Divider(),
      const SizedBox(height: 16),
      ..._informationFields(context),
      _specificationEditor(),
      if (_saving) ...[const SizedBox(height: 12), const LinearProgressIndicator(), const EngiText('Submitting listing and photos…')],
      if (_error != null) ...[
        const SizedBox(height: 16),
        Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
      const SizedBox(height: 24),
      Wrap(alignment: WrapAlignment.end, spacing: 12, runSpacing: 10, children: [
        TextButton(onPressed: _saving ? null : _cancel, child: const EngiText('Cancel')),
        FilledButton.icon(
          onPressed: _saving || _picking || _loadingCategories || _categoryError != null ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: EngiColors.accent,
            foregroundColor: EngiColors.accentInk),
          icon: _saving ? const SizedBox(width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_outlined),
          label: EngiText(_saving ? 'Submitting…' : widget.existing == null ? 'Submit for review' : 'Save and submit for review'),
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
        EngiText('Listing preview', style: _heading(context)),
        const SizedBox(height: 16),
        Container(height: 168, decoration: BoxDecoration(
          color: EngiColors.surface, borderRadius: BorderRadius.circular(8)),
          child: _ordered.isEmpty ? const Icon(Icons.memory_outlined, size: 46, color: EngiColors.muted)
            : _photo(_ordered.first)),
        const SizedBox(height: 12),
        EngiText(_selectedCategory?.name ?? 'Student listing',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
        const SizedBox(height: 6),
        Text(name.isEmpty ? 'Your component name' : name, maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(amount == null || !amount.isFinite || amount <= 0
          ? 'Price per item' : EngiProductCard.formatPrice(amount),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text('${_condition == 'new' ? 'New' : 'Used'} · Qty ${qty.isEmpty ? '—' : qty}',
          maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 10),
        Text(_photoCount == 0 ? 'No photo selected.' : '$_photoCount photo(s) selected.',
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
        const Text('You can manage WhatsApp sharing in Profile > Contact & privacy.',
          style: TextStyle(color: EngiColors.muted)),
      ])),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final heading = widget.existing == null ? 'Create a listing' : 'Edit your listing';
    final body = widget.modal ? _wizard(context) : EngiPageScroll(maxWidth: 1080, showBackToTop: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.embedded) ...[
            Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(
              onPressed: _saving ? null : _cancel,
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8)),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Back to my listings'))),
            const SizedBox(height: 8),
          ],
          Text(heading, style: _heading(context)),
          const SizedBox(height: 6),
          Text(widget.existing == null ? 'Share a component with the engineering community.'
            : 'Saving changes sends this listing back for review and hides it from the marketplace until approved.'),
          const SizedBox(height: 20),
          LayoutBuilder(builder: (context, area) {
            if (area.maxWidth >= (widget.embedded ? 820 : 760)) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 7, child: _form(context)),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: _preview(context)),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _form(context), const SizedBox(height: 16), _preview(context),
            ]);
          }),
        ],
      ),
    );
    return PopScope(
      canPop: _leaving || (!_saving && !_picking && !_dirty),
      onPopInvokedWithResult: (didPop, _) { if (!didPop) _cancel(); },
      child: widget.embedded ? body : Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Theme.of(context).colorScheme.surface,
          leading: widget.modal ? null : IconButton(tooltip: 'Back',
            onPressed: _saving ? null : _cancel,
            icon: const Icon(Icons.arrow_back)),
          actions: [if (widget.modal) IconButton(tooltip: 'Close listing editor',
            onPressed: _saving || _picking ? null : _cancel, icon: const Icon(Icons.close)), const SizedBox(width: 8)],
          title: EngiText(widget.existing == null ? 'Sell a component' : 'Edit listing',
            style: widget.modal ? Theme.of(context).textTheme.titleLarge?.copyWith(fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary) : null),
        ),
        body: body,
      ),
    );
  }
}
