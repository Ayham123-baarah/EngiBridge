import 'admin_section_widgets.dart';
import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';

class AdminMetric {
  const AdminMetric(this.label,this.value,this.icon,this.onTap,{this.seriesKey,this.attention=false,this.accent});
  final String label;
  final int? value;
  final IconData icon;
  final VoidCallback onTap;
  final String? seriesKey;
  final bool attention;
  final Color? accent;
}
class AdminTask {
  const AdminTask(this.label,this.count,this.icon,this.onTap);
  final String label;
  final int? count;
  final IconData icon;
  final VoidCallback onTap;
}
class AdminAction {
  const AdminAction(this.label,this.description,this.icon,this.onTap);
  final String label,description;
  final IconData icon;
  final VoidCallback onTap;
}
class AdminActivity {
  const AdminActivity(this.label,this.detail,this.date,this.icon);
  final String label,detail;
  final DateTime? date;
  final IconData icon;
}

/// History describes surviving records by creation date, not reconstructed snapshots.
List<int> adminSeries(List<dynamic> history,String key,int days) =>
  history.skip((history.length-days).clamp(0,history.length).toInt())
    .map((row)=>((row as Map)[key] as num).toInt()).toList(growable:false);

class AdminDashboardOverview extends StatelessWidget {
  const AdminDashboardOverview({super.key,required this.metrics,required this.tasks,required this.actions,
    required this.activity,required this.history,required this.days,required this.onDaysChanged,
    required this.onAudit,required this.extraMetrics, this.analytics=false,this.unavailable=false});
  final List<AdminMetric> metrics;
  final List<AdminTask> tasks;
  final List<AdminAction> actions;
  final List<AdminActivity> activity;
  final List<dynamic> history;
  final int days;
  final ValueChanged<int> onDaysChanged;
  final VoidCallback onAudit;
  final Map<String,int?> extraMetrics;
  final bool analytics,unavailable;

  Color _ink(BuildContext context) => Theme.of(context).brightness == Brightness.dark
      ? Theme.of(context).colorScheme.onSurface : const Color(0xFF472417);

  Color _border(BuildContext context) => Theme.of(context).brightness == Brightness.dark
      ? Theme.of(context).colorScheme.outlineVariant : const Color(0xFFDDC5A8);

  Color _teal(BuildContext context) => Theme.of(context).brightness == Brightness.dark
      ? Theme.of(context).colorScheme.secondary : const Color(0xFF087D78);

  Widget _surface(BuildContext context, Widget child, {
    VoidCallback? onTap, EdgeInsets padding = const EdgeInsets.all(14), bool inset = false,
  }) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(inset ? 11 : 15),
      side: BorderSide(color: _border(context)),
    );
    return Card(
      margin: EdgeInsets.zero, elevation: dark || inset ? 0 : 5,
      shadowColor: const Color(0xFF754520).withValues(alpha: .27),
      color: dark ? theme.colorScheme.surface : const Color(0xFFFBF3E6),
      surfaceTintColor: Colors.transparent, shape: shape, clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: dark ? null : BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: inset ? [const Color(0xFFFFF7EB), const Color(0xFFF3E3CB)]
            : [const Color(0xFFFFF8ED), const Color(0xFFF5E8D6)],
        )),
        child: onTap == null ? Padding(padding: padding, child: child)
          : InkWell(onTap: onTap, hoverColor: _teal(context).withValues(alpha: .045),
              child: Padding(padding: padding, child: child)),
      ),
    );
  }

  Widget _icon(BuildContext context, IconData icon, {Color? color, double size = 24, double box = 48}) {
    final ink = color ?? _teal(context);
    return Container(width: box, height: box, decoration: BoxDecoration(
      color: ink.withValues(alpha: .12), borderRadius: BorderRadius.circular(box >= 45 ? 13 : 9),
    ), child: Icon(icon, color: ink, size: size));
  }

  TextStyle _serif(BuildContext context, double size) => TextStyle(
    fontFamily: 'EngiSerif', fontSize: size, fontWeight: FontWeight.w700,
    color: _ink(context), height: 1.18,
  );

  Widget _title(BuildContext context, String label, IconData icon, {String? subtitle, Widget? trailing}) {
    final theme = Theme.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: _ink(context), size: 23), const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        EngiText(label, style: _serif(context, 21)),
        if (subtitle != null) EngiText(subtitle, style: theme.textTheme.bodySmall),
      ])), ?trailing,
    ]);
  }

  Widget _pill(BuildContext context, String label, Color color, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 2)],
      Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    ]),
  );

  Widget _metric(BuildContext context, AdminMetric metric, bool roomy) {
    final theme = Theme.of(context);
    final color = metric.attention && (metric.value ?? 0) > 0 ? theme.colorScheme.error : _teal(context);
    final points = metric.seriesKey == null ? const <int>[] : adminSeries(history, metric.seriesKey!, days);
    final delta = points.length > 1 ? points.last - points.first : 0;
    final percent = points.length > 1 && points.first > 0 ? (delta / points.first * 100).round() : null;
    final change = percent != null ? '${percent > 0 ? '+' : ''}$percent%' : '${delta > 0 ? '+' : ''}$delta';
    return _surface(context, Row(children: [
      _icon(context, metric.icon, color: color, size: roomy ? 32 : 25, box: roomy ? 56 : 44),
      const SizedBox(width: 14),
      Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        EngiText(metric.label, maxLines: 2, style: _serif(context, 16)),
        const SizedBox(height: 3),
        Text(metric.value?.toString() ?? '—', style: _serif(context, 32)),
      ])),
      if (points.length > 1 && roomy) SizedBox(width: 96, child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          _pill(context, change, color, icon: delta > 0 ? Icons.arrow_upward : delta < 0 ? Icons.arrow_downward : Icons.arrow_forward),
          const SizedBox(height: 4),
          SizedBox(height: 22, width: 96, child: CustomPaint(painter: _TrendPainter(points, color, grid: false))),
        ],
      )) else Icon(Icons.chevron_right, size: 18, color: theme.colorScheme.onSurfaceVariant),
    ]), onTap: metric.onTap, padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10));
  }

  Widget _periods(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: dark ? theme.colorScheme.surface : const Color(0xFFF7EBDC),
        border: Border.all(color: _border(context)), borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final d in [7,30,90]) Material(
          color: days == d ? const Color(0xFF086C68) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(borderRadius: BorderRadius.circular(6), onTap: () => onDaysChanged(d),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              child: EngiText('$d Days', style: TextStyle(fontSize: 11,
                color: days == d ? Colors.white : _ink(context), fontWeight: FontWeight.w600)))),
        ),
      ]),
    );
  }

  Widget _chart(BuildContext context, String key, String title, bool inlinePeriod) {
    final theme = Theme.of(context);
    final points = adminSeries(history, key, days);
    final dates = history.skip((history.length-days).clamp(0,history.length).toInt()).toList();
    final max = (points.fold<int>(1, (a,b) => a>b?a:b)/4).ceil()*4;
    const chartHeight = 110.0;
    final period = _periods(context);
    final label = _title(context, title, Icons.bar_chart_rounded, subtitle: 'Current records by creation date',
      trailing: inlinePeriod ? period : null);
    final ticks = dates.isEmpty ? <int>[] : List.generate(inlinePeriod ? 9 : 4,
      (i) => (i * (dates.length - 1) / (inlinePeriod ? 8 : 3)).round()).toSet().toList();
    return _surface(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      label,
      if (!inlinePeriod) ...[const SizedBox(height: 6), Align(alignment: AlignmentDirectional.centerEnd, child: period)],
      const SizedBox(height: 11),
      if (points.isEmpty) SizedBox(height: chartHeight+16, child: Center(child: EngiText(unavailable?'Statistics unavailable':'No activity recorded yet.')))
      else ...[
        Semantics(label: '${context.tr(title)}: ${points.first} – ${points.last}', child: Row(children: [
          SizedBox(height: chartHeight, width: 24, child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final v in {max, (max*.75).round(), (max*.5).round(), (max*.25).round(), 0})
                Text('$v', style: theme.textTheme.labelSmall?.copyWith(fontSize: 10)),
            ])),
          Expanded(child: SizedBox(height: chartHeight, child: _InteractiveTrend(
            key: ValueKey('admin-trend-$key'), values: points,
            dates: dates.map((row) => DateTime.parse('${(row as Map)['day']}')).toList(),
            color: _teal(context)))),
        ])),
        Padding(padding: const EdgeInsetsDirectional.only(start: 24, top: 4),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final i in ticks) Text(
              MaterialLocalizations.of(context).formatShortMonthDay(DateTime.parse('${(dates[i] as Map)['day']}')),
              style: theme.textTheme.labelSmall?.copyWith(fontSize: 10), textDirection: TextDirection.ltr),
          ])),
      ],
    ]));
  }

  Widget _recent(BuildContext context, bool roomy) {
    final theme = Theme.of(context);
    return _surface(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(context, 'Recent activity', Icons.history,
        trailing: TextButton(onPressed: onAudit, style: TextButton.styleFrom(padding: EdgeInsets.zero,
          minimumSize: const Size(0, 28), tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: _teal(context)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const EngiText('View audit log', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            const SizedBox(width: 4), const Icon(Icons.arrow_forward, size: 15),
          ]))),
      const SizedBox(height: 7),
      if (activity.isEmpty) const Padding(padding: EdgeInsets.all(20), child: EngiText('No recorded actions yet.')),
      for (final (index,item) in activity.take(3).indexed) ...[
        if (index > 0) Divider(height: 8, color: _border(context)),
        Row(children: [
          _icon(context,item.icon,size:22,box:40), const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            EngiText(item.label,maxLines:1,overflow:TextOverflow.ellipsis,style:theme.textTheme.bodyMedium?.copyWith(fontSize:13,fontWeight:FontWeight.w700)),
            Tooltip(message:item.detail,child:Text(item.detail,maxLines:1,overflow:TextOverflow.ellipsis,style:theme.textTheme.bodySmall?.copyWith(fontSize:12))),
            if (!roomy && item.date != null) Text(MaterialLocalizations.of(context).formatShortDate(item.date!.toLocal()),style:theme.textTheme.labelSmall),
          ])),
          if (roomy && item.date != null) ...[
            const SizedBox(width: 8),
            Tooltip(message: '${MaterialLocalizations.of(context).formatShortDate(item.date!.toLocal())} · ${TimeOfDay.fromDateTime(item.date!.toLocal()).format(context)}',
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(MaterialLocalizations.of(context).formatShortDate(item.date!.toLocal()),style:theme.textTheme.labelSmall),
                Text(TimeOfDay.fromDateTime(item.date!.toLocal()).format(context),style:theme.textTheme.labelSmall),
              ])),
          ],
        ]),
      ],
    ]));
  }

  Widget _attention(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _surface(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(context, 'Requires attention', Icons.shield_outlined, subtitle: 'Items that need your review or action.'),
      const SizedBox(height: 9),
      Material(color: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: _border(context))), clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (final (i,task) in tasks.indexed) ...[
            if (i>0) Divider(height: 1, color: _border(context)),
            InkWell(onTap: task.onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              child: Row(children: [
                Icon(task.icon, size: 18, color: _ink(context)), const SizedBox(width: 10),
                Expanded(child: EngiText(task.label, maxLines: 2, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                _pill(context, task.count?.toString() ?? '—', task.count == null ? scheme.onSurfaceVariant : task.count! > 0 ? scheme.error : _teal(context)),
                const SizedBox(width: 8), const Icon(Icons.chevron_right, size: 17),
              ]))),
          ],
        ])),
    ]));
  }

  Widget _quick(BuildContext context, double width) {
    final theme = Theme.of(context);
    final capacity = width >= 560 ? 4 : width >= 260 ? 2 : 1;
    final n = actions.length.clamp(1, capacity);
    final w = (width - (n-1)*8)/n;
    return _surface(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _title(context, 'Quick actions', Icons.rocket_launch_outlined, subtitle: 'Common administrative tasks, just a click away.',
        trailing: actions.length > 4 ? PopupMenuButton<int>(
          tooltip: context.tr('More actions'), icon: const Icon(Icons.more_horiz, size: 20),
          padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
          onSelected: (i) => actions[i].onTap(),
          itemBuilder: (_) => [for (var i=4;i<actions.length;i++) PopupMenuItem(value:i, child: EngiText(actions[i].label))],
        ) : null),
      const SizedBox(height: 9),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final action in actions.take(4)) SizedBox(width: w, height: 118,
          child: _surface(context, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children:[
              _icon(context, action.icon, size: 25, box: 40),
              const Spacer(), Icon(Icons.arrow_forward, color: _teal(context), size: 18),
            ]),
            const SizedBox(height: 6),
            EngiText(action.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: _serif(context, 14)),
            const SizedBox(height: 3),
            Expanded(child: EngiText(action.description,maxLines:2,overflow:TextOverflow.ellipsis,style:theme.textTheme.bodySmall?.copyWith(fontSize:11.5))),
          ]), onTap: action.onTap, padding: const EdgeInsets.all(10), inset: true)),
      ]),
    ]));
  }

  Widget _pair(Widget left,Widget right,int flexLeft,int flexRight,{bool equalHeight=false})=>LayoutBuilder(builder:(context,area){
    if(area.maxWidth<760) {
      return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[left,const SizedBox(height:14),right]);
    }
    final row=Row(crossAxisAlignment:equalHeight?CrossAxisAlignment.stretch:CrossAxisAlignment.start,children:[
      Expanded(flex:flexLeft,child:left),const SizedBox(width:14),Expanded(flex:flexRight,child:right),
    ]);
    return equalHeight?IntrinsicHeight(child:row):row;
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final width = area.maxWidth;
    final paired = width >= 920;
    final n = width >= 850 ? 3 : width >= 460 ? 2 : 1;
    final metricWidth = (width-(n-1)*12)/n;
    final quickWidth = paired ? (width-14)*.59-28 : width-28;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (unavailable) Padding(padding: const EdgeInsets.only(bottom:10),child:EngiText('Statistics unavailable',style:TextStyle(color:Theme.of(context).colorScheme.error))),
      if (!analytics) Wrap(spacing:12,runSpacing:12,children:[
        for (final metric in metrics) SizedBox(width:metricWidth,child:_metric(context,metric,metricWidth>=310)),
      ]),
      if (!analytics) const SizedBox(height:16),
      _pair(_chart(context,'users','User growth trend',width>=1160),
        analytics ? _chart(context,'components','Catalog growth trend',width>=1160) : _recent(context,width>=1160),6,5,equalHeight:true),
      const SizedBox(height:16),
      if (!analytics)
        if (paired) IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Expanded(flex:41,child:_attention(context)),const SizedBox(width:14),
          Expanded(flex:59,child:_quick(context,quickWidth)),
        ])) else Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          _attention(context),const SizedBox(height:14),_quick(context,quickWidth),
        ]),
      if (analytics) _surface(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        _title(context,'Platform totals',Icons.bar_chart),
        const SizedBox(height:12), AdminStats(items: [
          for (final entry in extraMetrics.entries) AdminStat(entry.key, entry.value, switch (entry.key) {
            'Published projects' => Icons.folder_outlined,
            'Available listings' => Icons.storefront_outlined,
            'Community posts' => Icons.forum_outlined,
            'Total orders' => Icons.shopping_bag_outlined,
            'Active orders' => Icons.pending_actions,
            'Completed orders' => Icons.check_circle_outline,
            'Categories' => Icons.category_outlined,
            'Active accounts' => Icons.person_outline,
            'Suspended accounts' => Icons.person_off_outlined,
            _ => Icons.bar_chart,
          }),
        ]),
      ])),
    ]);
  });
}

class _InteractiveTrend extends StatefulWidget {
  const _InteractiveTrend({super.key,required this.values,required this.dates,required this.color});
  final List<int> values;
  final List<DateTime> dates;
  final Color color;

  @override
  State<_InteractiveTrend> createState() => _InteractiveTrendState();
}

class _InteractiveTrendState extends State<_InteractiveTrend> {
  int? _selected;

  @override
  void didUpdateWidget(covariant _InteractiveTrend oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dates.length != widget.dates.length ||
        oldWidget.dates.firstOrNull != widget.dates.firstOrNull ||
        oldWidget.dates.lastOrNull != widget.dates.lastOrNull) {
      _selected = null;
    }
  }

  void _select(Offset position) {
    final width = context.size?.width ?? 0;
    if (width <= 6 || widget.values.isEmpty) { return; }
    final index = ((position.dx - 3) / (width - 6) * (widget.values.length - 1))
        .round().clamp(0, widget.values.length - 1).toInt();
    if (_selected != index) { setState(() => _selected = index); }
  }

  void _clear() {
    if (_selected != null) { setState(() => _selected = null); }
  }

  @override
  Widget build(BuildContext context) {
    final index = _selected;
    final theme = Theme.of(context);
    final tooltipOnLeft = index != null && index >= widget.values.length / 2;
    return MouseRegion(
      cursor: SystemMouseCursors.precise,
      onHover: (event) => _select(event.localPosition),
      onExit: (_) => _clear(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) => _select(details.localPosition),
        onTapCancel: _clear,
        child: Stack(fit: StackFit.expand,children:[
          CustomPaint(painter:_TrendPainter(widget.values,widget.color,selected:index)),
          if(index != null && index < widget.dates.length)
            Positioned(
              top: 6, left: tooltipOnLeft ? 6 : null, right: tooltipOnLeft ? null : 6,
              child: IgnorePointer(child: Material(
                key: const ValueKey('admin-chart-value-tooltip'),
                color: theme.brightness == Brightness.dark
                    ? theme.colorScheme.surface : const Color(0xFFFFF8ED),
                elevation: 3, borderRadius: BorderRadius.circular(8),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal:10,vertical:6),
                  child: Text(
                    '${MaterialLocalizations.of(context).formatShortMonthDay(widget.dates[index])} · ${widget.values[index]}',
                    style: theme.textTheme.bodySmall?.copyWith(fontWeight:FontWeight.w700,color:widget.color),
                  )),
              )),
            ),
        ]),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(this.values,this.color,{this.grid=true,this.selected});
  final List<int> values;
  final Color color;
  final bool grid;
  final int? selected;
  @override
  void paint(Canvas canvas,Size size){
    if(values.isEmpty||size.width<=0||size.height<=0) { return; }
    final peak=values.fold<int>(1,(a,b)=>a>b?a:b);
    final max=grid?(peak/4).ceil()*4:peak;
    final h=size.height-6;
    final points=List.generate(values.length,(i)=>Offset(
      values.length==1?size.width/2:3+(size.width-6)*i/(values.length-1),3+h*(1-values[i]/max)));
    if(grid) {
      for(final ratio in [0.0,.25,.5,.75,1.0]){
        final y=3+h*ratio;
        canvas.drawLine(Offset(0,y),Offset(size.width,y),Paint()..color=color.withValues(alpha:.13));
      }
    }
    final line=Path()..moveTo(points.first.dx,points.first.dy);
    for(var i=1;i<points.length;i++) {
      final a=points[i-1], b=points[i];
      if(grid) {
        line.lineTo(b.dx,b.dy);
      } else {
        final mid=(a.dx+b.dx)/2;
        line.cubicTo(mid,a.dy,mid,b.dy,b.dx,b.dy);
      }
    }
    final fill=Path.from(line)..lineTo(points.last.dx,size.height)..lineTo(points.first.dx,size.height)..close();
    canvas.drawPath(fill,Paint()..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
      colors:[color.withValues(alpha:.29),color.withValues(alpha:.025)]).createShader(Offset.zero&size));
    canvas.drawPath(line,Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=(grid?2.7:1.6)..strokeJoin=StrokeJoin.round..strokeCap=StrokeCap.round);
    if(grid) {
      for(final (i,point) in points.indexed) {
        if(i==0||i==points.length-1||i%((points.length/8).ceil())==0){
          canvas.drawCircle(point,4,Paint()..color=const Color(0xFFF9F2E6));
          canvas.drawCircle(point,2.7,Paint()..color=color);
        }
      }
    }
    final index=selected;
    if(index!=null && index>=0 && index<points.length) {
      final point=points[index];
      canvas.drawLine(Offset(point.dx,3),Offset(point.dx,size.height-3),
        Paint()..color=color.withValues(alpha:.55)..strokeWidth=1);
      canvas.drawCircle(point,6,Paint()..color=color.withValues(alpha:.18));
      canvas.drawCircle(point,4,Paint()..color=color);
    }
  }
  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate)=>oldDelegate.values!=values||oldDelegate.color!=color||oldDelegate.grid!=grid||oldDelegate.selected!=selected;
}

/// The dashboard's architectural ornament is painted locally, without raster assets.
class AdminBridgeWatermark extends StatelessWidget {
  const AdminBridgeWatermark({super.key,required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => IgnorePointer(child: ExcludeSemantics(
    child: CustomPaint(painter: _AdminBridgePainter(color), child: const SizedBox.expand()),
  ));
}
class _AdminBridgePainter extends CustomPainter {
  const _AdminBridgePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas,Size size) {
    canvas.save();
    canvas.scale(size.width/280,size.height/90);
    final pen=Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=1.25;
    final bridge=Path()..moveTo(0,65)..quadraticBezierTo(60,65,98,13)
      ..quadraticBezierTo(148,76,202,4)..quadraticBezierTo(238,53,280,68);
    canvas.drawPath(bridge,pen);
    for(final x in [98.0,202.0]) {
      canvas.drawRect(Rect.fromLTWH(x-2, x==98?12:4,4,x==98?68:80),pen);
      canvas.drawLine(Offset(x-5,80),Offset(x+5,80),pen);
    }
    for(var i=0;i<=20;i++) {
      final x=i*14.0;
      final double y;
      if(x<98) { y=65-52*(x/98)*(x/98); }
      else if(x<202) { final t=(x-98)/104; y=13*(1-t)+4*t+125*t*(1-t); }
      else { final t=(x-202)/78; y=4+64*(2*t-t*t); }
      canvas.drawLine(Offset(x,y),Offset(x,76),pen);
    }
    canvas.drawPath(Path()..moveTo(0,75)..quadraticBezierTo(140,68,280,79),pen..strokeWidth=2.4);
    canvas.drawPath(Path()..moveTo(0,79)..quadraticBezierTo(140,72,280,83),pen..strokeWidth=1.2);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _AdminBridgePainter oldDelegate)=>oldDelegate.color!=color;
}
