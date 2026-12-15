import 'dart:math';

import 'package:flutter/material.dart';

import '../design_system/widgets/engi_product_card.dart';
import '../l10n/engi_localization.dart';
import '../services/auth_session.dart';
import '../services/marketplace_repository.dart';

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

class MarketplaceOrdersScreen extends StatefulWidget {
  const MarketplaceOrdersScreen({super.key, required this.repository, this.sales = false,
    this.search = '', this.onChanged, this.focusOrderId});
  final MarketplaceRepository repository;
  final bool sales;
  final String search;
  final String? focusOrderId;
  final VoidCallback? onChanged;

  @override
  State<MarketplaceOrdersScreen> createState() => _MarketplaceOrdersScreenState();
}

class _MarketplaceOrdersScreenState extends State<MarketplaceOrdersScreen> {
  List<Map<String, dynamic>>? _orders;
  final _owner = authSession.user;
  bool _loading = false, _failed = false;
  String? _busyId;
  String _status = 'all';
  bool _actionFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading || !identical(_owner, authSession.user)) return;
    setState(() { _loading = true; _failed = false; });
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
      if (mounted && identical(_owner, authSession.user)) setState(() => _orders = rows);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _name(Map<String, dynamic> row, bool sales) {
    final person = row[sales ? 'buyer' : 'seller'];
    return person is Map ? person['name']?.toString() ?? '' : '';
  }

  Future<void> _act(String id, String action, String label) async {
    if (_busyId != null || !identical(_owner, authSession.user)) return;
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const EngiText('Confirm order action?'),
      content: EngiText(action == 'COMPLETE'
        ? 'Confirm receipt only after receiving the items and paying the seller.' : label),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: EngiText(label)),
      ],
    ));
    if (!mounted || confirmed != true || _busyId != null || !identical(_owner, authSession.user)) return;
    setState(() { _busyId = id; _actionFailed = false; });
    try {
      await widget.repository.updateOrder(id, action);
      if (!mounted || !identical(_owner, authSession.user)) return;
      await _load();
      if (mounted) widget.onChanged?.call();
    } catch (_) {
      if (mounted) {
        setState(() => _actionFailed = true);
        await _load();
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget _card(Map<String, dynamic> order) {
    final scheme = Theme.of(context).colorScheme;
    final status = order['status']?.toString() ?? '';
    final sales = widget.focusOrderId != null ? order['sellerId'] == _owner?.id : widget.sales;
    final id = order['id'].toString();
    final actions = marketplaceOrderActions(status, sales);
    final date = DateTime.tryParse(order['createdAt']?.toString() ?? '')?.toLocal();
    final color = status == 'REJECTED' || status == 'CANCELLED' ? scheme.error : scheme.secondary;
    return Card(key: ValueKey('marketplace-order-$id'), margin: const EdgeInsets.only(bottom: 12),
      color: scheme.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12, runSpacing: 8, children: [
            Text(order['title']?.toString() ?? '', style: Theme.of(context).textTheme.titleMedium),
            DecoratedBox(decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(8)),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: EngiText(orderStatusLabel(status), style: TextStyle(color: color)))),
          ]),
        const SizedBox(height: 8),
        Text('${context.tr(sales ? 'Buyer' : 'Seller')}: ${_name(order, sales)}'),
        if (date != null) Text(MaterialLocalizations.of(context).formatMediumDate(date)),
        const SizedBox(height: 8),
        Wrap(spacing: 20, runSpacing: 8, children: [
          Text('${context.tr('Quantity')}: ${order['quantity']}'),
          Text('${context.tr('Unit price')}: ${EngiProductCard.formatPrice(order['unitPriceIls'])}'),
          Text('${context.tr('Total price')}: ${EngiProductCard.formatPrice(order['totalPriceIls'])}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        const EngiText('Cash on pickup'),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final item in actions)
              if (item.action == 'ACCEPT' || item.action == 'COMPLETE')
                FilledButton(onPressed: _busyId != null || _loading ? null : () => _act(id, item.action, item.label),
                  child: EngiText(item.label))
              else OutlinedButton(onPressed: _busyId != null || _loading ? null : () => _act(id, item.action, item.label),
                child: EngiText(item.label)),
          ]),
        ],
      ])));
  }

  @override
  Widget build(BuildContext context) {
    final search = widget.search.trim().toLowerCase();
    final visible = (_orders ?? const <Map<String, dynamic>>[]).where((row) =>
      (_status == 'all' || row['status'] == _status) &&
      (search.isEmpty || '${row['title']} ${_name(row, widget.sales)} ${row['id']}'.toLowerCase().contains(search))).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Wrap(
        alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 8,
        children: [
          if (widget.focusOrderId == null) EngiText(widget.sales ? 'My sales' : 'My orders', style: Theme.of(context).textTheme.titleLarge),
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.focusOrderId == null) DropdownButton<String>(value: _status,
              items: [const DropdownMenuItem(value: 'all', child: EngiText('All statuses')),
                for (final status in ['PENDING', 'ACCEPTED', 'REJECTED', 'CANCELLED', 'COMPLETED'])
                  DropdownMenuItem(value: status, child: EngiText(orderStatusLabel(status)))],
              onChanged: (value) { if (value != null) setState(() => _status = value); }),
            IconButton(tooltip: context.tr('Refresh orders'), onPressed: _loading || _busyId != null ? null : _load,
              icon: const Icon(Icons.refresh)),
          ]),
        ])),
      if (_loading) const LinearProgressIndicator(),
      if (_failed || _actionFailed) Padding(padding: const EdgeInsets.all(8), child: EngiText(
        _actionFailed ? 'Order could not be updated. Refresh and retry.' : 'Could not load orders.',
        style: TextStyle(color: Theme.of(context).colorScheme.error))),
      Expanded(child: _orders == null && _loading ? const SizedBox.shrink()
        : visible.isEmpty ? Center(child: EngiText(_failed ? 'Could not load orders.'
          : widget.focusOrderId != null ? 'Order unavailable' : _orders?.isEmpty == true ? 'No orders yet' : 'No matching orders'))
        : ListView.builder(padding: const EdgeInsets.only(bottom: 20), itemCount: visible.length,
          itemBuilder: (_, index) => _card(visible[index]))),
    ]);
  }
}
