import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/widgets/engi_product_card.dart';
import '../l10n/engi_localization.dart';
import '../services/auth_session.dart';
import '../services/marketplace_repository.dart';
import '../services/messaging_repository.dart';
import '../services/messaging_realtime.dart';
import '../services/messaging_visibility.dart';
import '../models/profile_identity.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../design_system/widgets/engi_workspace_modal.dart';
import '../design_system/widgets/engi_notice.dart';
import 'messages_screen.dart';
import 'public_profile_screen.dart';

String _orderRequestId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

int? _priceCents(String value) {
  final match = RegExp(r'^(\d{1,10})(?:\.(\d{1,2}))?$').firstMatch(value);
  if (match == null) return null;
  return int.parse(match.group(1)!) * 100 + int.parse((match.group(2) ?? '').padRight(2, '0'));
}

Future<bool?> showMarketplacePurchase(BuildContext context, {
  required MarketplaceRepository repository,
  required String listingId,
  required String title,
  required String unitPrice,
  required int available,
}) => showDialog<bool>(context: context, barrierDismissible: false,
  builder: (_) => _PurchaseDialog(repository: repository, listingId: listingId,
    title: title, unitPrice: unitPrice, available: available));

class _PurchaseDialog extends StatefulWidget {
  const _PurchaseDialog({required this.repository, required this.listingId,
    required this.title, required this.unitPrice, required this.available});
  final MarketplaceRepository repository;
  final String listingId, title, unitPrice;
  final int available;

  @override
  State<_PurchaseDialog> createState() => _PurchaseDialogState();
}

class _PurchaseDialogState extends State<_PurchaseDialog> {
  final _quantity = TextEditingController(text: '1');
  final _form = GlobalKey<FormState>();
  String? _requestId;
  int? _requestQuantity;
  bool _busy = false, _failed = false;

  int get quantity => int.tryParse(_quantity.text.trim()) ?? 0;

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _form.currentState?.validate() != true || _priceCents(widget.unitPrice) == null) return;
    final requested = quantity;
    if (_requestQuantity != requested || _requestId == null) {
      _requestQuantity = requested;
      _requestId = _orderRequestId();
    }
    setState(() { _busy = true; _failed = false; });
    try {
      await widget.repository.createOrder(requestId: _requestId!, listingId: widget.listingId,
        quantity: requested, expectedUnitPriceIls: widget.unitPrice);
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() { _busy = false; _failed = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cents = _priceCents(widget.unitPrice);
    final total = (cents ?? 0) * quantity;
    final totalPrice = '${total ~/ 100}.${(total % 100).toString().padLeft(2, '0')}';
    return PopScope(canPop: !_busy, child: AlertDialog(
      title: const EngiText('Buy now'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Form(key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Text('${context.tr('Available units')}: ${widget.available}'),
          Text('${context.tr('Unit price')}: ${EngiProductCard.formatPrice(widget.unitPrice)}'),
          const SizedBox(height: 16),
          TextFormField(key: const ValueKey('order-quantity'), controller: _quantity, enabled: !_busy,
            keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.tr('Quantity'),
              border: const OutlineInputBorder()),
            validator: (_) => quantity < 1 || quantity > widget.available || quantity > 10000
              ? '1 – ${min(widget.available, 10000)}' : null,
            onChanged: (_) => setState(() {})),
          const SizedBox(height: 16),
          Text('${context.tr('Total price')}: ${EngiProductCard.formatPrice(totalPrice)}',
            style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const EngiText('Cash on pickup'),
          const SizedBox(height: 8),
          const EngiText('The requested quantity is reserved until the order is completed, rejected or cancelled.'),
          if (_failed) Padding(padding: const EdgeInsets.only(top: 12), child: EngiText(
            'Order could not be placed. Check stock and price or retry.',
            style: TextStyle(color: Theme.of(context).colorScheme.error))),
        ])))),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(false), child: const EngiText('Cancel')),
        FilledButton(onPressed: _busy || cents == null || cents <= 0 ? null : _submit,
          child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const EngiText('Place order')),
      ],
    ));
  }
}

String orderReference(String id) => id.replaceAll('-', '').substring(0, min(12, id.replaceAll('-', '').length)).toUpperCase();

String completedOrderTotal(List<Map<String, dynamic>> rows) {
  var cents = BigInt.zero;
  for (final row in rows) {
    if (row['status'] != 'COMPLETED') continue;
    final match = RegExp(r'^(\d{1,14})(?:\.(\d{1,2}))?$').firstMatch(row['totalPriceIls'].toString());
    if (match == null) continue;
    cents += BigInt.parse(match.group(1)!) * BigInt.from(100) + BigInt.parse((match.group(2) ?? '').padRight(2, '0'));
  }
  return '${cents ~/ BigInt.from(100)}.${(cents % BigInt.from(100)).toString().padLeft(2, '0')}';
}

bool marketplaceOrderMatchesStatus(String filter, Object? status) =>
  filter == 'all' || (filter == 'active' ? status == 'PENDING' || status == 'ACCEPTED' : status == filter);

String orderStatusLabel(String status) => switch (status) {
  'PENDING' => 'Order pending',
  'ACCEPTED' => 'Order accepted',
  'REJECTED' => 'Order rejected',
  'CANCELLED' => 'Order cancelled',
  'COMPLETED' => 'Order completed',
  _ => 'Order status',
};

List<({String action, String label})> marketplaceOrderActions(String status, bool sales) => [
  if (sales && status == 'PENDING') ...[
    (action: 'ACCEPT', label: 'Accept order'),
    (action: 'REJECT', label: 'Reject order'),
  ],
  if (status == 'PENDING' || status == 'ACCEPTED')
    (action: 'CANCEL', label: 'Cancel order'),
  if (!sales && status == 'ACCEPTED')
    (action: 'COMPLETE', label: 'Confirm receipt'),
];

/// Opens the same private, participant-scoped order view from a notification.
Future<void> showMarketplaceOrderDetails(BuildContext context, String orderId, {
  VoidCallback? onChanged,
}) async {
  final owner = authSession.user;
  var changed = false;
  await showEngiWorkspaceModal<void>(context, title: context.tr('Order details'),
    maxWidth: 700, maxHeight: 580, fitContent: true,
    builder: (_) => MarketplaceOrdersScreen(repository: const MarketplaceRepository(),
      focusOrderId: orderId, onChanged: () => changed = true));
  if (changed && context.mounted && identical(owner, authSession.user)) {
    onChanged?.call();
  }
}

class MarketplaceOrdersScreen extends StatefulWidget {
  const MarketplaceOrdersScreen({super.key, required this.repository, this.sales = false,
    this.search = '', this.onChanged, this.focusOrderId, this.active = true,
    this.refreshVersion = 0, this.contentInset = 0, this.onExplore});
  final MarketplaceRepository repository;
  final bool sales, active;
  final String search;
  final String? focusOrderId;
  final VoidCallback? onChanged, onExplore;
  final int refreshVersion;
  final double contentInset;

  @override
  State<MarketplaceOrdersScreen> createState() => _MarketplaceOrdersScreenState();
}

class _MarketplaceOrdersScreenState extends State<MarketplaceOrdersScreen> {
  List<Map<String, dynamic>>? _orders;
  final _owner = authSession.user;
  bool _loading = false, _failed = false, _requesting = false, _openingChat = false;
  Timer? _refreshTimer;
  StreamSubscription<Map<String, dynamic>>? _events;
  String? _busyId;
  String _status = 'all';
  bool _refreshQueued = false;
  final _scroll = ScrollController();
  bool _actionFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
    _events = messagingRealtime.events.listen((event) {
      if (_canRefresh && (event['type'] == 'activity_changed' || event['type'] == 'ready')) {
        unawaited(_load(silent: true));
      }
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (_canRefresh) unawaited(_load(silent: true));
    });
  }

  bool get _canRefresh => mounted && widget.active && _busyId == null && !_openingChat &&
    identical(_owner, authSession.user) &&
    messagingCanRefresh(WidgetsBinding.instance.lifecycleState) &&
    (ModalRoute.isCurrentOf(context) ?? true) && TickerMode.valuesOf(context).enabled;

  @override
  void didUpdateWidget(covariant MarketplaceOrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && (!oldWidget.active || oldWidget.refreshVersion != widget.refreshVersion)) {
      unawaited(_load(silent: true));
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _scroll.dispose();
    unawaited(_events?.cancel());
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted || !identical(_owner, authSession.user)) return;
    if (_requesting) { _refreshQueued = true; return; }
    _requesting = true;
    if (!silent) setState(() { _loading = true; _failed = false; });
    try {
      final List<Map<String, dynamic>> rows;
      if (widget.focusOrderId == null) {
        rows = await widget.repository.getOrders(sales: widget.sales);
      } else {
        final results = await Future.wait([
          widget.repository.getOrders(), widget.repository.getOrders(sales: true),
        ]);
        rows = results.expand((list) => list).where((row) => row['id'] == widget.focusOrderId).toList();
      }
      if (mounted && identical(_owner, authSession.user)) {
        setState(() { _orders = rows; _failed = false; });
      }
    } catch (_) {
      if (mounted && !silent) setState(() => _failed = true);
    } finally {
      _requesting = false;
      if (mounted && _loading) setState(() => _loading = false);
      if (_refreshQueued) {
        _refreshQueued = false;
        if (mounted && widget.active) unawaited(_load(silent: true));
      }
    }
  }

  String _name(Map<String, dynamic> row, bool sales) {
    final person = row[sales ? 'buyer' : 'seller'];
    return person is Map ? person['name']?.toString() ?? context.tr('Former account') : context.tr('Former account');
  }

  Future<void> _act(String id, String action, String label) async {
    if (_busyId != null || _requesting || !identical(_owner, authSession.user)) return;
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const EngiText('Confirm order action?'),
      content: EngiText(action == 'COMPLETE'
        ? 'Confirm receipt only after receiving the items and paying the seller.' : label),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: EngiText(label)),
      ],
    ));
    if (!mounted || confirmed != true || _busyId != null || _requesting || !identical(_owner, authSession.user)) return;
    setState(() { _busyId = id; _actionFailed = false; });
    try {
      await widget.repository.updateOrder(id, action);
      if (!mounted || !identical(_owner, authSession.user)) return;
      await _load();
      if (mounted) {
        widget.onChanged?.call();
        EngiNotice.show(context, context.tr('Order updated.'), kind: EngiNoticeKind.success);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _actionFailed = true);
        await _load();
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _message(String id) async {
    final owner = _owner;
    if (owner == null || _openingChat || !identical(owner, authSession.user)) return;
    setState(() => _openingChat = true);
    final repository = MessagingRepository();
    try {
      final chat = await repository.open(id);
      if (!mounted || !identical(owner, authSession.user)) return;
      await showEngiWorkspaceModal<void>(context, title: context.tr('Messenger'),
        maxWidth: 840, maxHeight: 660, builder: (routeContext) => Scaffold(
          appBar: AppBar(automaticallyImplyLeading: false, title: const EngiText('Messenger'),
            actions: [IconButton(onPressed: () => Navigator.of(routeContext).pop(),
              icon: const Icon(Icons.close))]),
          body: ListenableBuilder(listenable: authSession, builder: (_, _) =>
            identical(owner, authSession.user) ? MessagesScreen(viewerId: owner.id, repository: repository,
              initialConversation: chat, floating: true, realtime: messagingRealtime)
              : const Center(child: EngiText('Session ended.'))),
        ));
    } catch (_) {
      if (mounted && identical(owner, authSession.user)) {
        EngiNotice.show(context, context.tr('Could not open conversation.'), kind: EngiNoticeKind.error);
      }
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  Color _statusColor(String status) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (status) {
      'PENDING' => dark ? const Color(0xFFF6CE79) : const Color(0xFF8A5C14),
      'ACCEPTED' => dark ? const Color(0xFF9AC5F2) : const Color(0xFF275D91),
      'COMPLETED' => dark ? const Color(0xFF8CDCB1) : const Color(0xFF246C48),
      'REJECTED' => scheme.error,
      _ => scheme.onSurfaceVariant,
    };
  }

  Widget _thumbnail(Map<String, dynamic> order) {
    final scheme = Theme.of(context).colorScheme;
    final path = order['thumbnailPath']?.toString() ?? '';
    final valid = RegExp(r'^/marketplace/[a-f0-9-]{36}/images/[a-f0-9-]{36}\.webp$').hasMatch(path);
    final placeholder = Center(child: Icon(Icons.memory_outlined, size: 32, color: scheme.onSurfaceVariant));
    return Container(width: 84, height: 84, clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
      child: valid ? Image.network(
        Uri.parse(const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:3000')).resolve(path).toString(),
        fit: BoxFit.contain, errorBuilder: (_, _, _) => placeholder) : placeholder);
  }

  Widget _summary(List<Map<String, dynamic>> orders) {
    final scheme = Theme.of(context).colorScheme;
    final active = orders.where((row) => row['status'] == 'PENDING' || row['status'] == 'ACCEPTED').length;
    final completed = orders.where((row) => row['status'] == 'COMPLETED').length;
    final total = completedOrderTotal(orders);
    final metrics = [
      ('All orders', '${orders.length}', Icons.receipt_long_outlined, 'all'),
      ('Active orders', '$active', Icons.pending_actions_outlined, 'active'),
      ('Completed orders', '$completed', Icons.check_circle_outline, 'COMPLETED'),
      (widget.sales ? 'Completed sales total' : 'Completed purchases total', '₪${total.endsWith('.00') ? total.substring(0, total.length - 3) : total}', Icons.account_balance_wallet_outlined, 'COMPLETED'),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 760 ? 4 : constraints.maxWidth >= 380 ? 2 : 1;
      final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
      return Wrap(spacing: 10, runSpacing: 10, children: [
        for (final (label, value, icon, filter) in metrics)
          SizedBox(width: width, child: Card(margin: EdgeInsets.zero, elevation: 0,
            clipBehavior: Clip.antiAlias,
            color: _status == filter && filter != 'all' ? scheme.secondaryContainer : null,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: _status == filter && filter != 'all' ? scheme.secondary : scheme.outlineVariant)),
            child: InkWell(onTap: () => setState(() => _status = filter),
              child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                Icon(icon, color: scheme.secondary, size: 22), const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  EngiText(label, style: Theme.of(context).textTheme.bodySmall),
                  Text(value, style: Theme.of(context).textTheme.titleLarge, overflow: TextOverflow.ellipsis),
                ])),
                const Icon(Icons.chevron_right, size: 16),
              ]))))),
      ]);
    });
  }

  Widget _progress(String status) {
    final scheme = Theme.of(context).colorScheme;
    if (status == 'REJECTED' || status == 'CANCELLED') {
      return Row(children: [
        Icon(status == 'REJECTED' ? Icons.cancel_outlined : Icons.undo, size: 18, color: _statusColor(status)),
        const SizedBox(width: 8),
        const Expanded(child: EngiText('Reserved stock released')),
      ]);
    }
    final stage = status == 'COMPLETED' ? 2 : status == 'ACCEPTED' ? 1 : 0;
    const labels = ['Order placed', 'Order accepted', 'Order completed'];
    return Column(children: [
      Row(children: [
        for (var i = 0; i < labels.length; i++) Expanded(child: Stack(
          alignment: Alignment.center,
          children: [
            Row(children: [
              Expanded(child: Container(height: 2, color: i == 0 ? Colors.transparent :
                i <= stage ? scheme.secondary : scheme.outlineVariant)),
              const SizedBox(width: 24),
              Expanded(child: Container(height: 2, color: i == labels.length - 1 ? Colors.transparent :
                i < stage ? scheme.secondary : scheme.outlineVariant)),
            ]),
            Icon(i <= stage ? Icons.check_circle : Icons.radio_button_unchecked,
              color: i <= stage ? scheme.secondary : scheme.outline, size: 20),
          ],
        )),
      ]),
      const SizedBox(height: 5),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final label in labels) Expanded(child: EngiText(label,
          style: Theme.of(context).textTheme.labelSmall, maxLines: 2, textAlign: TextAlign.center)),
      ]),
    ]);
  }

  Widget _card(Map<String, dynamic> order) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = order['status']?.toString() ?? '';
    final sales = widget.focusOrderId != null ? order['sellerId'] == _owner?.id : widget.sales;
    final id = order['id'].toString();
    final person = order[sales ? 'buyer' : 'seller'];
    final otherId = order[sales ? 'buyerId' : 'sellerId'] as String?;
    final avatar = person is Map ? ProfileIdentity.mediaUrl(person['avatarUrl']) : null;
    final actions = marketplaceOrderActions(status, sales);
    final date = DateTime.tryParse(order['createdAt']?.toString() ?? '')?.toLocal();
    final color = _statusColor(status);
    final reference = orderReference(id);
    return Card(key: ValueKey('marketplace-order-$id'), margin: const EdgeInsets.only(bottom: 12),
      color: scheme.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12, runSpacing: 8, children: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('#$reference', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              IconButton(visualDensity: VisualDensity.compact, tooltip: context.tr('Copy order reference'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: id));
                  if (!mounted) return;
                  EngiNotice.show(context, context.tr('Order reference copied.'));
                }, icon: const Icon(Icons.copy_outlined, size: 16)),
              if (date != null) Text('${MaterialLocalizations.of(context).formatShortDate(date)} · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                style: theme.textTheme.bodySmall),
            ]),
            DecoratedBox(decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: EngiText(orderStatusLabel(status), style: TextStyle(color: color, fontWeight: FontWeight.w600)))),
          ]),
        const Divider(height: 20),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _thumbnail(order), const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(order['title']?.toString() ?? '', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('${context.tr('Quantity')}: ${order['quantity']} × ${EngiProductCard.formatPrice(order['unitPriceIls'])}', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            InkWell(borderRadius: BorderRadius.circular(8),
              onTap: otherId == null ? null : () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: otherId))),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
                ProfileAvatar(name: _name(order, sales), url: avatar, radius: 14), const SizedBox(width: 8),
                Expanded(child: Text('${context.tr(sales ? 'Buyer' : 'Seller')}: ${_name(order, sales)}',
                  style: theme.textTheme.bodyMedium, overflow: TextOverflow.ellipsis)),
                if (otherId != null) const Icon(Icons.chevron_right, size: 17),
              ]))),
          ])),
        ]),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.payments_outlined, color: scheme.secondary, size: 19), const SizedBox(width: 8),
              const EngiText('Cash on pickup'),
            ]),
            Text('${context.tr('Total price')}: ${EngiProductCard.formatPrice(order['totalPriceIls'])}',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ]),
        const SizedBox(height: 14),
        _progress(status),
        if (actions.isNotEmpty) ...[
          const Divider(height: 24),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final item in actions)
              if (item.action == 'ACCEPT' || item.action == 'COMPLETE')
                FilledButton(onPressed: _busyId != null || _loading ? null : () => _act(id, item.action, item.label),
                  child: EngiText(item.label))
              else OutlinedButton(onPressed: _busyId != null || _loading ? null : () => _act(id, item.action, item.label),
                child: EngiText(item.label)),
            if (otherId != null) TextButton.icon(onPressed: _openingChat ? null : () => _message(otherId),
              icon: const Icon(Icons.chat_bubble_outline, size: 18), label: EngiText(sales ? 'Message buyer' : 'Message seller')),
          ]),
        ],
      ])));
  }

  Widget _empty(bool filtered) {
    final theme = Theme.of(context);
    final focused = widget.focusOrderId != null;
    return Padding(padding: EdgeInsets.symmetric(vertical: focused ? 24 : 44),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(_failed ? Icons.error_outline : filtered ? Icons.search_off : Icons.receipt_long_outlined,
          size: 38, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(height: 12),
        EngiText(_failed ? 'Could not load orders.' : focused ? 'Order unavailable' :
          filtered ? 'No matching orders' : widget.sales ? 'No sales yet' : 'No orders yet',
          style: theme.textTheme.titleMedium),
        if (!_failed && !focused && !filtered) ...[
          const SizedBox(height: 6),
          EngiText(widget.sales ? 'Incoming purchase requests will appear here.' : 'Your purchases will appear here.',
            style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
          if (widget.onExplore != null && !widget.sales) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(onPressed: widget.onExplore,
              icon: const Icon(Icons.explore_outlined), label: const EngiText('Explore marketplace')),
          ],
        ],
        if (filtered && _status != 'all') TextButton(onPressed: () => setState(() => _status = 'all'),
          child: const EngiText('Clear filters')),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    if (!identical(_owner, authSession.user)) return const SizedBox.shrink();
    final focused = widget.focusOrderId != null;
    final search = widget.search.trim().toLowerCase();
    final visible = (_orders ?? const <Map<String, dynamic>>[]).where((row) =>
      marketplaceOrderMatchesStatus(_status, row['status']) &&
      (search.isEmpty || '${row['title']} ${_name(row, widget.sales)} ${row['id']}'.toLowerCase().contains(search))).toList();
    final padding = EdgeInsetsDirectional.only(start: focused ? 16 : 0, end: focused ? 16 : widget.contentInset);
    final list = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(controller: _scroll,
        scrollbarOrientation: context.isArabic ? ScrollbarOrientation.left : ScrollbarOrientation.right,
        child: ListView(controller: _scroll, primary: false, shrinkWrap: focused,
          padding: EdgeInsetsDirectional.fromSTEB(focused ? 16 : 0, 0, focused ? 16 : widget.contentInset, focused ? 4 : 20),
          children: [
            if (!focused && _orders != null) ...[_summary(_orders!), const SizedBox(height: 14)],
            if (_orders == null && _loading)
              const SizedBox(height: 64, child: Center(child: CircularProgressIndicator()))
            else if (visible.isEmpty) _empty(_orders?.isNotEmpty == true)
            else for (final order in visible) _card(order),
          ])),
    );
    return PopScope(canPop: !focused || _busyId == null, child: Column(
      mainAxisSize: focused ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: padding, child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Wrap(
          alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 8,
          children: [
            EngiText(focused ? 'Order details' : widget.sales ? 'My sales' : 'My orders', style: Theme.of(context).textTheme.titleLarge),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (!focused) DropdownButton<String>(value: _status,
                items: [const DropdownMenuItem(value: 'all', child: EngiText('All statuses')),
                  const DropdownMenuItem(value: 'active', child: EngiText('Active orders')),
                  for (final status in ['PENDING', 'ACCEPTED', 'REJECTED', 'CANCELLED', 'COMPLETED'])
                    DropdownMenuItem(value: status, child: EngiText(orderStatusLabel(status)))],
                onChanged: (value) { if (value != null) setState(() => _status = value); }),
              IconButton(tooltip: context.tr('Refresh orders'), onPressed: _loading || _busyId != null ? null : _load,
                icon: const Icon(Icons.refresh)),
              if (focused) IconButton(tooltip: context.tr('Close'), onPressed: _busyId != null ? null : () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close)),
            ]),
          ]))),
        if (_loading && _orders != null) const LinearProgressIndicator(),
        if (_failed || _actionFailed) Padding(padding: const EdgeInsets.all(8), child: EngiText(
          _actionFailed ? 'Order could not be updated. Refresh and retry.' : 'Could not load orders.',
          style: TextStyle(color: Theme.of(context).colorScheme.error))),
        Flexible(fit: focused ? FlexFit.loose : FlexFit.tight, child: list),
      ]));
  }
}
