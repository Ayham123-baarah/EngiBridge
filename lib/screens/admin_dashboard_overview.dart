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

  Widget _surface(BuildContext context,Widget child,{VoidCallback? onTap,EdgeInsets padding=const EdgeInsets.all(16)}) {
    final theme=Theme.of(context);
    final dark=theme.brightness==Brightness.dark;
    return Card(margin:EdgeInsets.zero,elevation:dark?0:2,
      shadowColor:const Color(0xFF724B2B).withValues(alpha:.18),
      color:dark?theme.colorScheme.surface:const Color(0xFFFBF3E6),
      surfaceTintColor:Colors.transparent,clipBehavior:Clip.antiAlias,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),
        side:BorderSide(color:dark?theme.colorScheme.outlineVariant:const Color(0xFFE1CEB4))),
      child:onTap==null?Padding(padding:padding,child:child):InkWell(onTap:onTap,child:Padding(padding:padding,child:child)));
  }
  Widget _icon(BuildContext context,IconData icon,{Color? color,double size=24}) {
    final ink=color??Theme.of(context).colorScheme.secondary;
    return Container(width:44,height:44,decoration:BoxDecoration(color:ink.withValues(alpha:.10),
      borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:ink,size:size));
  }
  Widget _title(BuildContext context,String label,IconData icon,{String? subtitle,Widget? trailing}) {
    final theme=Theme.of(context);
    return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Icon(icon,color:theme.colorScheme.primary,size:23),const SizedBox(width:9),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        EngiText(label,style:theme.textTheme.titleLarge?.copyWith(fontFamily:'EngiSerif',fontWeight:FontWeight.w700)),
        if(subtitle!=null)EngiText(subtitle,style:theme.textTheme.bodySmall),
      ])),?trailing,
    ]);
  }
  Widget _metric(BuildContext context,AdminMetric metric) {
    final theme=Theme.of(context);
    final color=metric.attention&&(metric.value??0)>0?theme.colorScheme.error:
      theme.brightness==Brightness.dark?Color.lerp(metric.accent??theme.colorScheme.secondary,Colors.white,.38)!:metric.accent??theme.colorScheme.secondary;
    final points=metric.seriesKey==null?const <int>[]:adminSeries(history,metric.seriesKey!,days);
    final delta=points.length>1?points.last-points.first:0;
    return _surface(context,Row(children:[
      _icon(context,metric.icon,color:color),const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        EngiText(metric.label,maxLines:2,style:theme.textTheme.bodyMedium?.copyWith(fontWeight:FontWeight.w600)),
        Text(metric.value?.toString()??'—',style:theme.textTheme.headlineMedium?.copyWith(fontFamily:'EngiSerif',fontWeight:FontWeight.w700,color:theme.colorScheme.primary)),
      ])),
      if(points.length>1)SizedBox(width:70,child:Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
        Text(delta>0?'+$delta':'$delta',style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:color)),
        const SizedBox(height:5),SizedBox(height:24,width:70,child:CustomPaint(painter:_TrendPainter(points,color,grid:false))),
      ]))else Icon(Icons.chevron_right,size:18,color:theme.colorScheme.onSurfaceVariant),
    ]),onTap:metric.onTap,padding:const EdgeInsets.all(13));
  }
  Widget _chart(BuildContext context,String key,String title) {
    final theme=Theme.of(context);
    final points=adminSeries(history,key,days);
    final dates=history.skip((history.length-days).clamp(0,history.length).toInt()).toList();
    final max=points.fold<int>(2,(a,b)=>a>b?a:b);
    const chartHeight=166.0;
    return _surface(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      _title(context,title,Icons.show_chart,subtitle:'Current records by creation date'),
      const SizedBox(height:10),
      Align(alignment:AlignmentDirectional.centerEnd,child:Wrap(spacing:6,children:[
        for(final d in [7,30,90]) ChoiceChip(label:EngiText('$d Days'),selected:days==d,onSelected:(_)=>onDaysChanged(d)),
      ])),
      const SizedBox(height:10),
      if(points.isEmpty)SizedBox(height:chartHeight+18,child:Center(child:EngiText(unavailable?'Statistics unavailable':'No activity recorded yet.')))
      else ...[
        Semantics(label:'${context.tr(title)}: ${points.first} – ${points.last}',child:Row(children:[
          SizedBox(height:chartHeight,width:34,child:Column(mainAxisAlignment:MainAxisAlignment.spaceBetween,
            children:[Text('$max',style:theme.textTheme.labelSmall),Text('${max~/2}',style:theme.textTheme.labelSmall),Text('0',style:theme.textTheme.labelSmall)])),
          Expanded(child:SizedBox(height:chartHeight,child:CustomPaint(painter:_TrendPainter(points,theme.colorScheme.secondary)))),
        ])),
        Padding(padding:const EdgeInsetsDirectional.only(start:34),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
          for(final i in {0,dates.length~/2,dates.length-1})
            Text('${(dates[i] as Map)['day']}'.substring(5),style:theme.textTheme.labelSmall,textDirection:TextDirection.ltr),
        ])),
      ],
    ]));
  }
  Widget _recent(BuildContext context) {
    final theme=Theme.of(context);
    return _surface(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      _title(context,'Recent activity',Icons.history,trailing:TextButton(onPressed:onAudit,child:const EngiText('View audit log'))),
      const SizedBox(height:8),
      if(activity.isEmpty)const Padding(padding:EdgeInsets.all(20),child:EngiText('No recorded actions yet.')),
      for(final (index,item) in activity.take(4).indexed)...[
        if(index>0)const Divider(height:12),
        Row(children:[_icon(context,item.icon,size:20),const SizedBox(width:10),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            EngiText(item.label,maxLines:1,overflow:TextOverflow.ellipsis,style:theme.textTheme.bodyMedium?.copyWith(fontWeight:FontWeight.w700)),
            Text(item.detail,maxLines:1,overflow:TextOverflow.ellipsis,style:theme.textTheme.bodySmall),
            if(item.date!=null)Text('${MaterialLocalizations.of(context).formatShortDate(item.date!.toLocal())} · ${TimeOfDay.fromDateTime(item.date!.toLocal()).format(context)}',style:theme.textTheme.labelSmall),
          ])),
        ]),
      ],
    ]));
  }
  Widget _attention(BuildContext context) {
    final scheme=Theme.of(context).colorScheme;
    return _surface(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      _title(context,'Requires attention',Icons.shield_outlined,subtitle:'Items that need your review or action.'),
      const SizedBox(height:10),
      for(final task in tasks) ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:Icon(task.icon,size:21),
        title:EngiText(task.label),onTap:task.onTap,trailing:Row(mainAxisSize:MainAxisSize.min,children:[
          Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:3),decoration:BoxDecoration(
            color:(task.count==null?scheme.onSurfaceVariant:task.count!>0?scheme.error:scheme.secondary).withValues(alpha:.12),
            borderRadius:BorderRadius.circular(20)),child:Text(task.count?.toString()??'—',style:TextStyle(fontWeight:FontWeight.bold,
              color:task.count==null?scheme.onSurfaceVariant:task.count!>0?scheme.error:scheme.secondary))),
          const SizedBox(width:8),const Icon(Icons.chevron_right,size:19),
        ])),
    ]));
  }
  Widget _quick(BuildContext context) => _surface(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _title(context,'Quick actions',Icons.bolt_outlined,subtitle:'Common administrative tasks, just a click away.'),
    const SizedBox(height:12),
    LayoutBuilder(builder:(context,area){
      final n=area.maxWidth>=460?3:area.maxWidth>=270?2:1;
      final w=(area.maxWidth-(n-1)*8)/n;
      return Wrap(spacing:8,runSpacing:8,children:[
        for(final action in actions)SizedBox(width:w,height:112,child:_surface(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Icon(action.icon,color:Theme.of(context).colorScheme.secondary),const Spacer(),const Icon(Icons.arrow_forward,size:15)]),
          const SizedBox(height:7),EngiText(action.label,maxLines:2,style:const TextStyle(fontWeight:FontWeight.w700)),
          Expanded(child:EngiText(action.description,maxLines:2,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.bodySmall)),
        ]),onTap:action.onTap,padding:const EdgeInsets.all(10))),
      ]);
    }),
  ]));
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
  Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(unavailable)Padding(padding:const EdgeInsets.only(bottom:10),child:EngiText('Statistics unavailable',style:TextStyle(color:Theme.of(context).colorScheme.error))),
    if(!analytics)LayoutBuilder(builder:(context,area){
      final n=area.maxWidth>=850?3:area.maxWidth>=460?2:1;
      final w=(area.maxWidth-(n-1)*12)/n;
      return Wrap(spacing:12,runSpacing:12,children:[for(final metric in metrics)SizedBox(width:w,child:_metric(context,metric))]);
    }),
    if(!analytics)const SizedBox(height:16),
    _pair(_chart(context,'users','User growth trend'),analytics?_chart(context,'components','Catalog growth trend'):_recent(context),6,5,equalHeight:true),
    const SizedBox(height:16),
    if(!analytics)_pair(_attention(context),_quick(context),4,6),
    if(analytics)_surface(context,Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      _title(context,'Platform totals',Icons.bar_chart),
      const SizedBox(height:12),Wrap(spacing:12,runSpacing:12,children:[
        for(final entry in extraMetrics.entries)SizedBox(width:180,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          EngiText(entry.key),Text(entry.value?.toString()??'—',style:Theme.of(context).textTheme.headlineMedium),
        ])),
      ]),
    ])),
  ]);
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(this.values,this.color,{this.grid=true});
  final List<int> values;
  final Color color;
  final bool grid;
  @override
  void paint(Canvas canvas,Size size){
    if(values.isEmpty||size.width<=0||size.height<=0) { return; }
    final max=values.fold<int>(2,(a,b)=>a>b?a:b);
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
    for(final point in points.skip(1)) {
      line.lineTo(point.dx,point.dy);
    }
    final fill=Path.from(line)..lineTo(points.last.dx,size.height)..lineTo(points.first.dx,size.height)..close();
    canvas.drawPath(fill,Paint()..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
      colors:[color.withValues(alpha:.24),color.withValues(alpha:.015)]).createShader(Offset.zero&size));
    canvas.drawPath(line,Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=(grid?2.4:1.6)..strokeJoin=StrokeJoin.round..strokeCap=StrokeCap.round);
    if(grid) {
      for(final (i,point) in points.indexed) {
        if(i==0||i==points.length-1||i%((points.length/8).ceil())==0){
          canvas.drawCircle(point,3,Paint()..color=color);
        }
      }
    }
  }
  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate)=>oldDelegate.values!=values||oldDelegate.color!=color||oldDelegate.grid!=grid;
}
