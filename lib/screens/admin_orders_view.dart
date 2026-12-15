import 'admin_section_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/engi_localization.dart';
import '../services/auth_session.dart';
import '../design_system/widgets/engi_product_card.dart';
import 'marketplace_orders_screen.dart';

/// Staff review queue. It intentionally never marks an order paid or received.
class AdminOrdersView extends StatefulWidget {
  const AdminOrdersView({super.key, this.totalOrders, this.activeOrders, this.completedOrders, this.onChanged});
  final int? totalOrders, activeOrders, completedOrders;
  final VoidCallback? onChanged;

  @override
  State<AdminOrdersView> createState() => _AdminOrdersViewState();
}

class _AdminOrdersViewState extends State<AdminOrdersView> {
  final _search = TextEditingController();
  String _status = '';
  int _page = 0, _total = 0, _attention = 0, _generation = 0;
  bool _loading = true, _failed = false, _busy = false;
  List<Map<String,dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() { _loading = true; _failed = false; });
    try {
      final path = Uri(path:'/administration/orders', queryParameters:{
        'page':'$_page', if(_status.isNotEmpty)'status':_status,
        if(_search.text.trim().isNotEmpty)'q':_search.text.trim(),
      }).toString();
      final data = await authSession.authorizedRequest('GET',path);
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = (data['items'] as List).map((row)=>Map<String,dynamic>.from(row as Map)).toList();
        _total = data['total'] as int;
        _attention = data['needsAttention'] as int;
      });
    } catch (_) {
      if (mounted && generation == _generation) setState(()=>_failed=true);
    } finally {
      if (mounted && generation == _generation) setState(()=>_loading=false);
    }
  }

  void _apply() {
    _page=0;
    _load();
  }

  Future<void> _cancel(Map<String,dynamic> row) async {
    if (_busy) return;
    final reason=await showDialog<String>(context:context,builder:(_)=>const _CancelOrderDialog());
    if (!mounted || reason==null) return;
    setState(()=>_busy=true);
    try {
      await authSession.authorizedRequest('PATCH','/administration/orders/${row['id']}/cancel',body:{'reason':reason});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(context.tr('Order cancelled. Reserved stock released.'))));
      widget.onChanged?.call();
      await _load();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(context.tr('Order could not be updated. Refresh and retry.'))));
    } finally {
      if (mounted) setState(()=>_busy=false);
    }
  }

  String _person(Object? value) {
    if(value is! Map) return context.tr('Former account');
    return '${value['name']}${value['status']=='SUSPENDED'?' · ${context.tr('SUSPENDED')}':''}';
  }

  Widget _row(Map<String,dynamic> row) {
    final theme=Theme.of(context);
    final status='${row['status']}';
    final id='${row['id']}';
    final date=DateTime.tryParse('${row['createdAt']}')?.toLocal();
    final canCancel=(status=='PENDING'||status=='ACCEPTED') &&
      authSession.user?.id!=row['buyerId'] && authSession.user?.id!=row['sellerId'];
    return Card(
      margin:const EdgeInsets.only(bottom:10),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:BorderSide(color:theme.colorScheme.outlineVariant)),
      child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Wrap(alignment:WrapAlignment.spaceBetween,crossAxisAlignment:WrapCrossAlignment.center,spacing:12,runSpacing:8,children:[
          Row(mainAxisSize:MainAxisSize.min,children:[
            Text('#${orderReference(id)}',style:theme.textTheme.labelLarge),
            IconButton(tooltip:context.tr('Copy order reference'),icon:const Icon(Icons.copy_outlined,size:16),
              onPressed:()=>Clipboard.setData(ClipboardData(text:id))),
            if(date!=null) Text(MaterialLocalizations.of(context).formatShortDate(date),style:theme.textTheme.bodySmall),
          ]),
          Wrap(spacing:8,runSpacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[
            if(row['requiresAttention']==true) Chip(label:const EngiText('Requires attention'),avatar:Icon(Icons.warning_amber_rounded,color:theme.colorScheme.error,size:18)),
            AdminTag(label: orderStatusLabel(status), color: switch (status) {
              'COMPLETED' => const Color(0xFF28724C),
              'PENDING' => const Color(0xFF986719),
              'ACCEPTED' => const Color(0xFF326D9D),
              'REJECTED' => theme.colorScheme.error,
              'CANCELLED' => theme.colorScheme.onSurfaceVariant,
              _ => adminAccent(context),
            }),
          ]),
        ]),
        const Divider(),
        Text('${row['title']}',style:theme.textTheme.titleMedium),
        const SizedBox(height:6),
        Wrap(spacing:24,runSpacing:8,children:[
          Text('${context.tr('Buyer')}: ${_person(row['buyer'])}'),
          Text('${context.tr('Seller')}: ${_person(row['seller'])}'),
          Text('${context.tr('Quantity')}: ${row['quantity']}'),
          Text('${context.tr('Total price')}: ${EngiProductCard.formatPrice(row['totalPriceIls'])}',style:theme.textTheme.titleSmall),
        ]),
        if(canCancel) ...[
          const SizedBox(height:12),
          Align(alignment:AlignmentDirectional.centerEnd,child:OutlinedButton.icon(
            onPressed:_busy||_loading?null:()=>_cancel(row),
            icon:const Icon(Icons.cancel_outlined),label:const EngiText('Cancel order'))),
        ],
      ])),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      AdminStats(items: [
        AdminStat('Total orders', widget.totalOrders, Icons.shopping_bag_outlined),
        AdminStat('Active orders', widget.activeOrders, Icons.pending_actions),
        AdminStat('Completed orders', widget.completedOrders, Icons.check_circle_outline),
        AdminStat('Requires attention', _loading || _failed ? null : _attention, Icons.warning_amber_rounded, onTap: _busy ? null : () { _status = 'attention'; _apply(); }),
      ]),
      const SizedBox(height:16),
      AdminSection(title: 'Order management', description: 'Review purchases and resolve stalled orders.', count: _loading || _failed ? null : _total, children: [
        Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
          ChoiceChip(label:const EngiText('All statuses'),selected:_status.isEmpty,onSelected:_busy?null:(_){_status='';_apply();}),
          ChoiceChip(label:Text('${context.tr('Requires attention')} · $_attention'),selected:_status=='attention',
            onSelected:_busy?null:(_){_status='attention';_apply();}),
          DropdownButton<String>(
            value:const ['PENDING','ACCEPTED','REJECTED','CANCELLED','COMPLETED'].contains(_status)?_status:null,
            hint:const EngiText('Order status'),
            items:[for(final value in const ['PENDING','ACCEPTED','REJECTED','CANCELLED','COMPLETED'])
              DropdownMenuItem(value:value,child:EngiText(orderStatusLabel(value)))],
            onChanged:_busy?null:(value){if(value!=null){_status=value;_apply();}}),
          IconButton(tooltip:context.tr('Refresh'),onPressed:_busy||_loading?null:_load,icon:const Icon(Icons.refresh)),
        ]),
        const SizedBox(height:8),
        TextField(controller:_search,maxLength:200,onSubmitted:(_)=>_apply(),decoration:InputDecoration(
          hintText:context.tr('Search by title, member or full order ID'),counterText:'',
          prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:_apply,icon:const Icon(Icons.arrow_forward),tooltip:context.tr('Search')))),
        const SizedBox(height:8),
        const EngiText('Active orders unchanged for 72 hours or involving suspended accounts require review.'),
      const SizedBox(height:16),
      if(_loading) const LinearProgressIndicator()
      else if(_failed) Center(child:TextButton(onPressed:_load,child:const EngiText('Retry')))
      else ...[
        if(_rows.isEmpty) const AdminEmpty(title: 'No orders yet', description: 'Orders matching the selected filters will appear here.', icon: Icons.shopping_bag_outlined),
        for(final row in _rows) _row(row),
        Row(mainAxisAlignment:MainAxisAlignment.end,children:[
          Text('$_total ${context.tr('results')}'),
          IconButton(tooltip:context.tr('Previous page'),onPressed:_page>0&&!_busy?(){_page--;_load();}:null,icon:const Icon(Icons.chevron_left)),
          Text('${_page+1}'),
          IconButton(tooltip:context.tr('Next page'),onPressed:(_page+1)*50<_total&&!_busy?(){_page++;_load();}:null,icon:const Icon(Icons.chevron_right)),
        ]),
      ],
      ]),
    ]);
  }
}

class _CancelOrderDialog extends StatefulWidget {
  const _CancelOrderDialog();

  @override
  State<_CancelOrderDialog> createState()=>_CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<_CancelOrderDialog> {
  final _reason=TextEditingController();
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context)=>AlertDialog(
    title:const EngiText('Cancel order'),
    content:SizedBox(width:400,child:Column(mainAxisSize:MainAxisSize.min,children:[
      const EngiText('Confirm that no handover or payment took place. Cancellation releases the reserved stock and notifies both participants.'),
      const SizedBox(height:12),
      TextField(controller:_reason,maxLength:500,maxLines:3,onChanged:(_)=>setState((){}),
        decoration:InputDecoration(labelText:context.tr('Cancellation reason'))),
    ])),
    actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child:const EngiText('Back')),
      FilledButton(onPressed:_reason.text.trim().length<5?null:()=>Navigator.pop(context,_reason.text.trim()),child:const EngiText('Cancel order')),
    ]);
}
